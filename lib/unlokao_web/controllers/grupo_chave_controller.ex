defmodule UnlokaoWeb.GrupoChaveController do
  use UnlokaoWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Unlokao.Acessos
  alias Unlokao.Acessos.GrupoChave
  alias UnlokaoWeb.{ApiDoc, Schemas}

  action_fallback UnlokaoWeb.FallbackController

  plug :put_view, json: UnlokaoWeb.AcessoJSON

  tags(["Tipos de usuário e grupos de chaves"])

  operation(:index,
    summary: "Lista os grupos de chaves",
    description: "Admin ou guarda.",
    parameters:
      ApiDoc.paginacao(
        busca: ApiDoc.filtro("Procura no nome", %Schema{type: :string}),
        chave_id:
          ApiDoc.filtro("Só os grupos que têm esta chave", %Schema{type: :string, format: :uuid})
      ),
    responses:
      [ok: ApiDoc.json("Grupos", Schemas.GrupoChaveLista)] ++ ApiDoc.erros_admin([:validacao])
  )

  def index(conn, params) do
    with {:ok, pagina} <- Acessos.list_grupos(params) do
      render(conn, :grupos, pagina: pagina)
    end
  end

  operation(:show,
    summary: "Detalha um grupo de chaves",
    description: "Admin ou guarda.",
    parameters: ApiDoc.id(),
    responses:
      [ok: ApiDoc.json("Grupo", Schemas.GrupoChaveResposta)] ++
        ApiDoc.erros_admin([:nao_encontrado])
  )

  def show(conn, %{"id" => id}) do
    with {:ok, grupo} <- Acessos.fetch_grupo(id) do
      render(conn, :grupo, grupo: grupo)
    end
  end

  operation(:create,
    summary: "Cria um grupo de chaves",
    description: "Só admin.",
    request_body: ApiDoc.corpo(Schemas.GrupoChaveEntrada),
    responses:
      [created: ApiDoc.json("Grupo criado", Schemas.GrupoChaveResposta)] ++
        ApiDoc.erros_admin([:conflito, :validacao])
  )

  def create(conn, params) do
    with {:ok, %GrupoChave{} = grupo} <- Acessos.create_grupo(params) do
      conn
      |> put_status(:created)
      |> render(:grupo, grupo: grupo)
    end
  end

  operation(:update,
    summary: "Edita um grupo de chaves",
    description: "Só admin. `chave_ids`, quando enviado, substitui a lista inteira.",
    parameters: ApiDoc.id(),
    request_body: ApiDoc.corpo(Schemas.GrupoChaveEdicao),
    responses:
      [ok: ApiDoc.json("Grupo atualizado", Schemas.GrupoChaveResposta)] ++
        ApiDoc.erros_admin([:nao_encontrado, :conflito, :validacao])
  )

  def update(conn, %{"id" => id} = params) do
    with {:ok, grupo} <- Acessos.fetch_grupo(id),
         {:ok, %GrupoChave{} = grupo} <- Acessos.update_grupo(grupo, params) do
      render(conn, :grupo, grupo: grupo)
    end
  end

  operation(:delete,
    summary: "Apaga um grupo de chaves",
    description: "Só admin. Os tipos que usavam o grupo perdem o acesso às chaves dele.",
    parameters: ApiDoc.id(),
    responses: [no_content: "Apagado"] ++ ApiDoc.erros_admin([:nao_encontrado])
  )

  def delete(conn, %{"id" => id}) do
    with {:ok, grupo} <- Acessos.fetch_grupo(id),
         {:ok, _} <- Acessos.delete_grupo(grupo) do
      send_resp(conn, :no_content, "")
    end
  end
end
