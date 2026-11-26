defmodule UnlokaoWeb.TipoUsuarioController do
  use UnlokaoWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Unlokao.Acessos
  alias Unlokao.Acessos.TipoUsuario
  alias UnlokaoWeb.{ApiDoc, Schemas}

  action_fallback UnlokaoWeb.FallbackController

  plug :put_view, json: UnlokaoWeb.AcessoJSON

  tags(["Tipos de usuário e grupos de chaves"])

  operation(:index,
    summary: "Lista os tipos de usuário",
    description: "Admin ou guarda.",
    parameters: ApiDoc.paginacao(busca: ApiDoc.filtro("Procura no nome", %Schema{type: :string})),
    responses:
      [ok: ApiDoc.json("Tipos", Schemas.TipoUsuarioLista)] ++ ApiDoc.erros_admin([:validacao])
  )

  def index(conn, params) do
    with {:ok, pagina} <- Acessos.list_tipos(params) do
      render(conn, :tipos, pagina: pagina)
    end
  end

  operation(:show,
    summary: "Detalha um tipo de usuário",
    description: "Admin ou guarda.",
    parameters: ApiDoc.id(),
    responses:
      [ok: ApiDoc.json("Tipo", Schemas.TipoUsuarioResposta)] ++
        ApiDoc.erros_admin([:nao_encontrado])
  )

  def show(conn, %{"id" => id}) do
    with {:ok, tipo} <- Acessos.fetch_tipo(id) do
      render(conn, :tipo, tipo: tipo)
    end
  end

  operation(:create,
    summary: "Cria um tipo de usuário",
    description: "Só admin.",
    request_body: ApiDoc.corpo(Schemas.TipoUsuarioEntrada),
    responses:
      [created: ApiDoc.json("Tipo criado", Schemas.TipoUsuarioResposta)] ++
        ApiDoc.erros_admin([:conflito, :validacao])
  )

  def create(conn, params) do
    with {:ok, %TipoUsuario{} = tipo} <- Acessos.create_tipo(params) do
      conn
      |> put_status(:created)
      |> render(:tipo, tipo: tipo)
    end
  end

  operation(:update,
    summary: "Edita um tipo de usuário",
    description: "Só admin. `grupo_ids`, quando enviado, substitui a lista inteira.",
    parameters: ApiDoc.id(),
    request_body: ApiDoc.corpo(Schemas.TipoUsuarioEdicao),
    responses:
      [ok: ApiDoc.json("Tipo atualizado", Schemas.TipoUsuarioResposta)] ++
        ApiDoc.erros_admin([:nao_encontrado, :conflito, :validacao])
  )

  def update(conn, %{"id" => id} = params) do
    with {:ok, tipo} <- Acessos.fetch_tipo(id),
         {:ok, %TipoUsuario{} = tipo} <- Acessos.update_tipo(tipo, params) do
      render(conn, :tipo, tipo: tipo)
    end
  end

  operation(:delete,
    summary: "Apaga um tipo de usuário",
    description: "Só admin. Quem tinha o tipo fica sem tipo.",
    parameters: ApiDoc.id(),
    responses: [no_content: "Apagado"] ++ ApiDoc.erros_admin([:nao_encontrado])
  )

  def delete(conn, %{"id" => id}) do
    with {:ok, tipo} <- Acessos.fetch_tipo(id),
         {:ok, _} <- Acessos.delete_tipo(tipo) do
      send_resp(conn, :no_content, "")
    end
  end
end
