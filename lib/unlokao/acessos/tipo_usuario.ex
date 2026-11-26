defmodule Unlokao.Acessos.TipoUsuario do
  @moduledoc """
  Tipo de usuário criado pelo admin (ex.: "Zelador", "Monitor de laboratório").

  Só define o acesso às chaves restritas: `acesso_total` libera todas; senão valem as chaves
  dos grupos escolhidos. O perfil (login, guarita, admin) continua no próprio usuário.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Unlokao.Acessos.GrupoChave
  alias Unlokao.Usuarios.Usuario

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "tipos_usuario" do
    field :nome, :string
    field :descricao, :string
    field :acesso_total, :boolean, default: false

    field :grupo_ids, {:array, Ecto.UUID}, virtual: true
    # Preenchido pelo contexto nas listagens: quantas pessoas ativas têm este tipo.
    field :total_usuarios, :integer, virtual: true, default: 0

    many_to_many :grupos, GrupoChave,
      join_through: "tipo_usuario_grupos",
      join_keys: [tipo_id: :id, grupo_id: :id],
      on_replace: :delete

    has_many :usuarios, Usuario, foreign_key: :tipo_id

    timestamps(type: :utc_datetime)
  end

  def changeset(tipo, attrs) do
    tipo
    |> cast(attrs, [:nome, :descricao, :acesso_total, :grupo_ids])
    |> update_change(:nome, &String.trim/1)
    |> validate_required([:nome])
    |> validate_length(:nome, max: 80)
    |> validate_length(:descricao, max: 255)
    |> unique_constraint(:nome,
      name: :tipos_usuario_nome_index,
      message: "já está em uso por outro tipo"
    )
  end
end
