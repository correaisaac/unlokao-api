defmodule UnlokaoWeb.AcessoJSON do
  @moduledoc "JSON dos tipos de usuário, grupos de chaves e do resumo de acesso de uma pessoa."

  alias Unlokao.Acessos.{GrupoChave, TipoUsuario}
  alias Unlokao.Chaves.{Autorizacao, Chave}

  def grupos(%{pagina: pagina}), do: UnlokaoWeb.PaginacaoJSON.render(pagina, &grupo_data/1)
  def grupo(%{grupo: grupo}), do: %{data: grupo_data(grupo)}

  def tipos(%{pagina: pagina}), do: UnlokaoWeb.PaginacaoJSON.render(pagina, &tipo_data/1)
  def tipo(%{tipo: tipo}), do: %{data: tipo_data(tipo)}

  def usuario(%{acessos: %{tipo: tipo, autorizacoes: autorizacoes}}) do
    %{
      data: %{
        tipo: tipo && tipo_com_chaves(tipo),
        autorizacoes: Enum.map(autorizacoes, &autorizacao/1)
      }
    }
  end

  defp grupo_data(%GrupoChave{} = grupo) do
    %{
      id: grupo.id,
      nome: grupo.nome,
      descricao: grupo.descricao,
      chaves: Enum.map(grupo.chaves, &chave/1),
      inserted_at: grupo.inserted_at,
      updated_at: grupo.updated_at
    }
  end

  defp tipo_data(%TipoUsuario{} = tipo) do
    %{
      id: tipo.id,
      nome: tipo.nome,
      descricao: tipo.descricao,
      acesso_total: tipo.acesso_total,
      grupos: Enum.map(tipo.grupos, &%{id: &1.id, nome: &1.nome}),
      total_usuarios: tipo.total_usuarios,
      inserted_at: tipo.inserted_at,
      updated_at: tipo.updated_at
    }
  end

  defp tipo_com_chaves(%TipoUsuario{} = tipo) do
    %{
      id: tipo.id,
      nome: tipo.nome,
      acesso_total: tipo.acesso_total,
      grupos:
        Enum.map(
          tipo.grupos,
          &%{id: &1.id, nome: &1.nome, chaves: Enum.map(&1.chaves, fn c -> chave(c) end)}
        )
    }
  end

  defp autorizacao(%Autorizacao{} = autorizacao) do
    %{
      id: autorizacao.id,
      chave: chave(autorizacao.chave),
      autorizado_por: pessoa(autorizacao.autorizado_por),
      valida_ate: autorizacao.valida_ate,
      vigente: Autorizacao.vigente?(autorizacao),
      inserted_at: autorizacao.inserted_at
    }
  end

  defp chave(%Chave{} = chave) do
    %{
      id: chave.id,
      codigo: chave.codigo,
      espaco: chave.espaco,
      bloco: chave.bloco,
      status: chave.status,
      restrita: chave.restrita
    }
  end

  defp pessoa(nil), do: nil

  defp pessoa(usuario) do
    %{id: usuario.id, nome: usuario.nome, email: usuario.email, matricula: usuario.matricula}
  end
end
