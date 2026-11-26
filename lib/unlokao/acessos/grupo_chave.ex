defmodule Unlokao.Acessos.GrupoChave do
  @moduledoc "Grupo de chaves (a \"tag\"), usado pelos tipos de usuário para dar acesso a várias chaves."
  use Ecto.Schema
  import Ecto.Changeset

  alias Unlokao.Acessos.TipoUsuario
  alias Unlokao.Chaves.Chave

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "grupos_chave" do
    field :nome, :string
    field :descricao, :string

    # Lista enviada pelo admin; o contexto troca pelas chaves de verdade.
    field :chave_ids, {:array, Ecto.UUID}, virtual: true

    many_to_many :chaves, Chave,
      join_through: "grupo_chave_chaves",
      join_keys: [grupo_id: :id, chave_id: :id],
      on_replace: :delete

    many_to_many :tipos, TipoUsuario,
      join_through: "tipo_usuario_grupos",
      join_keys: [grupo_id: :id, tipo_id: :id]

    timestamps(type: :utc_datetime)
  end

  def changeset(grupo, attrs) do
    grupo
    |> cast(attrs, [:nome, :descricao, :chave_ids])
    |> update_change(:nome, &String.trim/1)
    |> validate_required([:nome])
    |> validate_length(:nome, max: 80)
    |> validate_length(:descricao, max: 255)
    |> unique_constraint(:nome,
      name: :grupos_chave_nome_index,
      message: "já está em uso por outro grupo"
    )
  end
end
