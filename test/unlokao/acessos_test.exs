defmodule Unlokao.AcessosTest do
  use Unlokao.DataCase

  import Unlokao.ChavesFixtures
  import Unlokao.UsuariosFixtures

  alias Unlokao.{Acessos, Chaves, Usuarios}

  describe "grupos de chaves" do
    test "cria com chaves e troca a lista na edição" do
      lab1 = chave_fixture(codigo: "LAB-1")
      lab2 = chave_fixture(codigo: "LAB-2")

      assert {:ok, grupo} = Acessos.create_grupo(%{nome: " Laboratórios ", chave_ids: [lab1.id]})
      assert grupo.nome == "Laboratórios"
      assert Enum.map(grupo.chaves, & &1.codigo) == ["LAB-1"]

      assert {:ok, grupo} = Acessos.update_grupo(grupo, %{chave_ids: [lab2.id, lab1.id]})
      assert Enum.map(grupo.chaves, & &1.codigo) == ["LAB-1", "LAB-2"]

      assert {:ok, grupo} = Acessos.update_grupo(grupo, %{chave_ids: []})
      assert grupo.chaves == []
    end

    test "nome repetido (sem diferenciar maiúsculas) dá erro" do
      {:ok, _} = Acessos.create_grupo(%{nome: "Laboratórios"})
      assert {:error, changeset} = Acessos.create_grupo(%{nome: "laboratórios"})
      assert "já está em uso por outro grupo" in errors_on(changeset).nome
    end

    test "chave que não existe dá erro no campo" do
      assert {:error, changeset} =
               Acessos.create_grupo(%{nome: "X", chave_ids: [Ecto.UUID.generate()]})

      assert "tem item que não existe" in errors_on(changeset).chave_ids
    end

    test "filtra pelos grupos que têm a chave" do
      lab = chave_fixture()
      {:ok, com} = Acessos.create_grupo(%{nome: "Com", chave_ids: [lab.id]})
      {:ok, _sem} = Acessos.create_grupo(%{nome: "Sem"})

      assert {:ok, %{itens: [%{id: id}]}} = Acessos.list_grupos(%{"chave_id" => lab.id})
      assert id == com.id
    end
  end

  describe "tipos de usuário" do
    test "cria, conta as pessoas e apagar deixa a pessoa sem tipo" do
      {:ok, grupo} = Acessos.create_grupo(%{nome: "Laboratórios"})

      assert {:ok, tipo} =
               Acessos.create_tipo(%{nome: "Monitor de laboratório", grupo_ids: [grupo.id]})

      assert [%{nome: "Laboratórios"}] = tipo.grupos
      assert tipo.total_usuarios == 0

      usuario = usuario_fixture(tipo_id: tipo.id)
      assert {:ok, %{total_usuarios: 1}} = Acessos.fetch_tipo(tipo.id)

      assert {:ok, _} = Acessos.delete_tipo(tipo)
      assert {:ok, %{tipo_id: nil}} = Usuarios.fetch_usuario(usuario.id)
    end

    test "o autocadastro ignora o tipo" do
      {:ok, tipo} = Acessos.create_tipo(%{nome: "Zelador", acesso_total: true})

      {:ok, usuario} =
        Usuarios.autocadastrar_usuario(%{
          nome: "Ana",
          email: unique_usuario_email(),
          matricula: unique_usuario_matricula(),
          perfil: "aluno",
          senha: "senha-segura-123",
          tipo_id: tipo.id
        })

      assert usuario.tipo_id == nil
    end
  end

  describe "pode_retirar?/2 com tipos" do
    setup do
      %{restrita: chave_fixture(restrita: true), outra: chave_fixture(restrita: true)}
    end

    test "sem tipo nem autorização, não pode", %{restrita: restrita} do
      refute Chaves.pode_retirar?(restrita.id, usuario_fixture().id)
    end

    test "tipo com acesso total pode qualquer chave", %{restrita: restrita, outra: outra} do
      {:ok, zelador} = Acessos.create_tipo(%{nome: "Zelador", acesso_total: true})
      usuario = usuario_fixture(tipo_id: zelador.id)

      assert Chaves.pode_retirar?(restrita.id, usuario.id)
      assert Chaves.pode_retirar?(outra.id, usuario.id)
    end

    test "tipo com grupo só pode as chaves do grupo", %{restrita: restrita, outra: outra} do
      {:ok, grupo} = Acessos.create_grupo(%{nome: "Labs", chave_ids: [restrita.id]})
      {:ok, monitor} = Acessos.create_tipo(%{nome: "Monitor", grupo_ids: [grupo.id]})
      usuario = usuario_fixture(tipo_id: monitor.id)

      assert Chaves.pode_retirar?(restrita.id, usuario.id)
      refute Chaves.pode_retirar?(outra.id, usuario.id)

      # Tirar a chave do grupo tira o acesso de quem tem o tipo.
      {:ok, _} = Acessos.update_grupo(grupo, %{chave_ids: []})
      refute Chaves.pode_retirar?(restrita.id, usuario.id)
    end
  end

  test "acessos_do_usuario/1 junta tipo, grupos e autorizações diretas" do
    admin = usuario_fixture(perfil: :admin)
    lab = chave_fixture(codigo: "LAB-9", restrita: true)
    alm = chave_fixture(codigo: "ALM-9", restrita: true)
    {:ok, grupo} = Acessos.create_grupo(%{nome: "Labs", chave_ids: [lab.id]})
    {:ok, monitor} = Acessos.create_tipo(%{nome: "Monitor", grupo_ids: [grupo.id]})
    usuario = usuario_fixture(tipo_id: monitor.id)
    {:ok, _} = Chaves.autorizar(alm, %{usuario_id: usuario.id}, admin)

    assert %{
             tipo: %{nome: "Monitor", grupos: [%{nome: "Labs", chaves: [%{codigo: "LAB-9"}]}]},
             autorizacoes: [%{chave: %{codigo: "ALM-9"}}]
           } = Acessos.acessos_do_usuario(usuario)
  end
end
