defmodule Unlokao.Acessos do
  @moduledoc """
  Tipos de usuário e grupos de chaves: quem pode retirar chaves restritas além da lista de
  cada chave.

  Uma chave restrita pode ser retirada por quem:
    * está na lista da chave (`Unlokao.Chaves.Autorizacao`), dentro da validade; ou
    * tem um tipo com `acesso_total`; ou
    * tem um tipo com um grupo que contém a chave.
  """

  import Ecto.Query, warn: false
  alias Unlokao.Repo

  alias Unlokao.Acessos.{GrupoChave, TipoUsuario}
  alias Unlokao.Chaves.{Autorizacao, Chave}
  alias Unlokao.Paginacao
  alias Unlokao.Usuarios.Usuario

  # Grupos de chaves

  @doc "Lista os grupos em ordem de nome. Filtros: `busca` (nome) e `chave_id` (grupos com a chave)."
  def list_grupos(params \\ %{}) do
    with {:ok, params} <- Paginacao.validar(params, %{busca: :string, chave_id: Ecto.UUID}) do
      query =
        Enum.reduce(params, GrupoChave, fn
          {:busca, busca}, query ->
            where(query, [g], ilike(g.nome, ^Paginacao.contem(busca)))

          {:chave_id, chave_id}, query ->
            where(
              query,
              [g],
              g.id in subquery(
                from gc in "grupo_chave_chaves",
                  where: gc.chave_id == type(^chave_id, Ecto.UUID),
                  select: gc.grupo_id
              )
            )

          _, query ->
            query
        end)

      pagina = query |> order_by([:nome, :id]) |> Paginacao.paginar(params)
      {:ok, %{pagina | itens: Repo.preload(pagina.itens, chaves: chaves_ativas())}}
    end
  end

  def fetch_grupo(id) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         %GrupoChave{} = grupo <- Repo.get(GrupoChave, uuid) do
      {:ok, Repo.preload(grupo, chaves: chaves_ativas())}
    else
      _ -> {:error, :not_found}
    end
  end

  def create_grupo(attrs) do
    %GrupoChave{chaves: []}
    |> GrupoChave.changeset(attrs)
    |> associar(:chave_ids, :chaves, where(Chave, ativo: true))
    |> Repo.insert()
    |> recarregar_grupo()
  end

  def update_grupo(%GrupoChave{} = grupo, attrs) do
    grupo
    |> Repo.preload(chaves: chaves_ativas())
    |> GrupoChave.changeset(attrs)
    |> associar(:chave_ids, :chaves, where(Chave, ativo: true))
    |> Repo.update()
    |> recarregar_grupo()
  end

  @doc "Apaga o grupo. Os tipos que o usavam perdem o acesso às chaves dele."
  def delete_grupo(%GrupoChave{} = grupo), do: Repo.delete(grupo)

  defp recarregar_grupo({:ok, grupo}),
    do: {:ok, Repo.preload(grupo, [chaves: chaves_ativas()], force: true)}

  defp recarregar_grupo(erro), do: erro

  # Tipos de usuário

  @doc "Lista os tipos em ordem de nome, com os grupos e quantas pessoas têm cada um."
  def list_tipos(params \\ %{}) do
    with {:ok, params} <- Paginacao.validar(params, %{busca: :string}) do
      query =
        case params do
          %{busca: busca} -> where(TipoUsuario, [t], ilike(t.nome, ^Paginacao.contem(busca)))
          _ -> TipoUsuario
        end

      pagina = query |> order_by([:nome, :id]) |> Paginacao.paginar(params)
      {:ok, %{pagina | itens: completar_tipos(pagina.itens)}}
    end
  end

  def fetch_tipo(id) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         %TipoUsuario{} = tipo <- Repo.get(TipoUsuario, uuid) do
      {:ok, hd(completar_tipos([tipo]))}
    else
      _ -> {:error, :not_found}
    end
  end

  def create_tipo(attrs) do
    %TipoUsuario{grupos: []}
    |> TipoUsuario.changeset(attrs)
    |> associar(:grupo_ids, :grupos, GrupoChave)
    |> Repo.insert()
    |> recarregar_tipo()
  end

  def update_tipo(%TipoUsuario{} = tipo, attrs) do
    tipo
    |> Repo.preload(:grupos)
    |> TipoUsuario.changeset(attrs)
    |> associar(:grupo_ids, :grupos, GrupoChave)
    |> Repo.update()
    |> recarregar_tipo()
  end

  @doc "Apaga o tipo. Quem tinha este tipo fica sem tipo (e sem o acesso que vinha dele)."
  def delete_tipo(%TipoUsuario{} = tipo), do: Repo.delete(tipo)

  defp recarregar_tipo({:ok, tipo}), do: {:ok, hd(completar_tipos([tipo]))}
  defp recarregar_tipo(erro), do: erro

  defp completar_tipos([]), do: []

  defp completar_tipos(tipos) do
    ids = Enum.map(tipos, & &1.id)

    totais =
      Repo.all(
        from u in Usuario,
          where: u.ativo and u.tipo_id in ^ids,
          group_by: u.tipo_id,
          select: {u.tipo_id, count(u.id)}
      )
      |> Map.new()

    tipos
    |> Repo.preload([grupos: from(g in GrupoChave, order_by: g.nome)], force: true)
    |> Enum.map(&%{&1 | total_usuarios: Map.get(totais, &1.id, 0)})
  end

  # Acesso de uma pessoa

  @doc """
  O que a pessoa pode retirar além das chaves livres: o tipo dela (com os grupos e as chaves) e
  as autorizações diretas (inclusive as vencidas, para o admin ver e renovar).
  """
  def acessos_do_usuario(%Usuario{} = usuario) do
    usuario =
      Repo.preload(
        usuario,
        [tipo: [grupos: {from(g in GrupoChave, order_by: g.nome), chaves: chaves_ativas()}]],
        force: true
      )

    autorizacoes =
      Repo.all(
        from a in Autorizacao,
          join: c in assoc(a, :chave),
          where: a.usuario_id == ^usuario.id and c.ativo,
          order_by: [c.codigo, a.id],
          preload: [:autorizado_por, chave: c]
      )

    %{tipo: usuario.tipo, autorizacoes: autorizacoes}
  end

  @doc "O tipo da pessoa dá acesso à chave (acesso total ou grupo com a chave)?"
  def acesso_pelo_tipo?(chave_id, usuario_id) do
    Repo.exists?(
      from u in Usuario,
        join: t in assoc(u, :tipo),
        where: u.id == ^usuario_id and t.acesso_total
    ) or
      Repo.exists?(
        from u in Usuario,
          join: t in assoc(u, :tipo),
          join: g in assoc(t, :grupos),
          join: c in assoc(g, :chaves),
          where: u.id == ^usuario_id and c.id == ^chave_id
      )
  end

  defp chaves_ativas, do: from(c in Chave, where: c.ativo, order_by: c.codigo)

  # Troca a lista de ids enviada (`chave_ids`, `grupo_ids`) pelos registros. Id que não existe
  # vira erro no campo, para o admin não achar que salvou algo que não salvou.
  defp associar(changeset, campo, assoc, query) do
    case Ecto.Changeset.fetch_change(changeset, campo) do
      {:ok, ids} ->
        ids = Enum.uniq(ids || [])
        itens = Repo.all(from x in query, where: x.id in ^ids)

        if length(itens) == length(ids),
          do: Ecto.Changeset.put_assoc(changeset, assoc, itens),
          else: Ecto.Changeset.add_error(changeset, campo, "tem item que não existe")

      :error ->
        changeset
    end
  end
end
