defmodule Unlokao.Usuarios.Usuario do
  use Ecto.Schema
  import Ecto.Changeset

  @perfis_de_autocadastro [:aluno, :professor, :servidor]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "usuarios" do
    field :nome, :string
    field :email, :string
    field :matricula, :string
    field :telefone, :string
    field :perfil, Ecto.Enum, values: [:aluno, :professor, :servidor, :guarda, :admin]
    field :senha, :string, virtual: true, redact: true
    field :senha_hash, :string, redact: true
    field :ativo, :boolean, default: true

    # Tipo criado pelo admin (ex.: "Zelador"): só define o acesso às chaves restritas.
    belongs_to :tipo, Unlokao.Acessos.TipoUsuario

    timestamps(type: :utc_datetime)
  end

  @doc "Cadastro de um usuário novo (#6), feito por um admin."
  def create_changeset(usuario, attrs) do
    usuario
    |> cast(attrs, [:nome, :email, :matricula, :telefone, :perfil, :senha, :tipo_id])
    |> validar_campos()
    |> validar_senha()
  end

  @doc """
  Cadastro feito pela própria pessoa: `guarda` e `admin` só um admin cadastra, e o tipo
  (que dá acesso a chaves restritas) também.
  """
  def autocadastro_changeset(usuario, attrs) do
    usuario
    |> cast(attrs, [:nome, :email, :matricula, :telefone, :perfil, :senha])
    |> validar_campos()
    |> validar_senha()
    |> validate_inclusion(:perfil, @perfis_de_autocadastro, message: "não é permitido")
  end

  @doc "Troca ou redefinição de senha (#13, #14)."
  def senha_changeset(usuario, attrs) do
    usuario
    |> cast(attrs, [:senha])
    |> validar_senha()
  end

  @doc "Edição de um usuário (#7). A senha não muda por aqui: isso é do fluxo de login."
  def update_changeset(usuario, attrs) do
    usuario
    |> cast(attrs, [:nome, :email, :matricula, :telefone, :perfil, :tipo_id])
    |> validar_campos()
  end

  @doc "Exclusão lógica (#8): o usuário é desativado, mas o histórico fica."
  def delete_changeset(usuario), do: change(usuario, ativo: false)

  defp validar_campos(changeset) do
    changeset
    |> update_change(:email, &normalizar_email/1)
    |> update_change(:matricula, &String.trim/1)
    |> validate_required([:nome, :email, :matricula, :perfil])
    |> validate_format(:email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/, message: "não é um e-mail válido")
    |> unique_constraint(:email, message: "já está em uso por outro usuário")
    |> unique_constraint(:matricula, message: "já está em uso por outro usuário")
    |> foreign_key_constraint(:tipo_id, message: "não encontrado")
  end

  @doc "E-mails são comparados sem espaços nas pontas e em minúsculas."
  def normalizar_email(email), do: email |> String.trim() |> String.downcase()

  defp validar_senha(changeset) do
    changeset
    |> validate_required([:senha])
    |> validate_length(:senha, min: 8, max: 72)
    |> gerar_hash_da_senha()
  end

  defp gerar_hash_da_senha(%Ecto.Changeset{valid?: true, changes: %{senha: senha}} = changeset) do
    changeset
    |> put_change(:senha_hash, Pbkdf2.hash_pwd_salt(senha))
    |> delete_change(:senha)
  end

  defp gerar_hash_da_senha(changeset), do: changeset
end
