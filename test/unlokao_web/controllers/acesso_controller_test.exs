defmodule UnlokaoWeb.AcessoControllerTest do
  use UnlokaoWeb.ConnCase

  import Unlokao.ChavesFixtures
  import Unlokao.UsuariosFixtures

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  setup :autenticar_admin

  test "admin cria grupo e tipo, dá o tipo a alguém e a pessoa passa a poder retirar", ctx do
    %{conn: conn} = ctx
    lab = chave_fixture(restrita: true)
    pessoa = usuario_fixture()

    grupo =
      conn
      |> post(~p"/api/grupos-chave", nome: "Laboratórios", chave_ids: [lab.id])
      |> json_response(201)
      |> Map.get("data")

    assert [%{"id" => lab_id}] = grupo["chaves"]
    assert lab_id == lab.id

    tipo =
      conn
      |> post(~p"/api/tipos-usuario", nome: "Monitor de laboratório", grupo_ids: [grupo["id"]])
      |> json_response(201)
      |> Map.get("data")

    assert %{"acesso_total" => false, "grupos" => [%{"nome" => "Laboratórios"}]} = tipo

    assert %{"tipo_id" => tipo_id} =
             conn
             |> patch(~p"/api/usuarios/#{pessoa}", tipo_id: tipo["id"])
             |> json_response(200)
             |> Map.get("data")

    assert tipo_id == tipo["id"]

    assert %{"tipo" => %{"nome" => "Monitor de laboratório", "grupos" => [_]}} =
             conn
             |> get(~p"/api/usuarios/#{pessoa}/acessos")
             |> json_response(200)
             |> Map.get("data")

    resposta = post(conn, ~p"/api/emprestimos", chave_id: lab.id, usuario_id: pessoa.id)
    assert json_response(resposta, 201)
  end

  test "editar e apagar tipo", %{conn: conn} do
    %{"id" => id} =
      conn
      |> post(~p"/api/tipos-usuario", nome: "Zelador")
      |> json_response(201)
      |> Map.get("data")

    assert %{"acesso_total" => true} =
             conn
             |> patch(~p"/api/tipos-usuario/#{id}", acesso_total: true)
             |> json_response(200)
             |> Map.get("data")

    assert response(delete(conn, ~p"/api/tipos-usuario/#{id}"), 204)
    assert json_response(get(conn, ~p"/api/tipos-usuario/#{id}"), 404)
  end

  test "409 para nome repetido e 422 sem nome", %{conn: conn} do
    post(conn, ~p"/api/grupos-chave", nome: "Labs")

    assert %{"nome" => _} =
             json_response(post(conn, ~p"/api/grupos-chave", nome: "labs"), 409)["errors"]

    assert %{"nome" => _} =
             json_response(post(conn, ~p"/api/tipos-usuario", nome: ""), 422)["errors"]
  end

  test "guarda consulta mas não altera", %{conn: conn} do
    guarda = autenticar(conn, usuario_fixture(perfil: :guarda))

    assert json_response(get(guarda, ~p"/api/tipos-usuario"), 200)
    assert json_response(get(guarda, ~p"/api/grupos-chave"), 200)
    assert json_response(post(guarda, ~p"/api/tipos-usuario", nome: "X"), 403)
  end

  test "GET /me/acessos mostra as autorizações da própria pessoa", %{conn: conn, admin: admin} do
    pessoa = usuario_fixture()
    chave = chave_fixture(restrita: true)
    {:ok, _} = Unlokao.Chaves.autorizar(chave, %{usuario_id: pessoa.id}, admin)

    assert %{"tipo" => nil, "autorizacoes" => [%{"vigente" => true}]} =
             conn
             |> recycle()
             |> delete_req_header("authorization")
             |> autenticar(pessoa)
             |> get(~p"/api/me/acessos")
             |> json_response(200)
             |> Map.get("data")
  end
end
