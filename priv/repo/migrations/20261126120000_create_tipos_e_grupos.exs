defmodule Unlokao.Repo.Migrations.CreateTiposEGrupos do
  use Ecto.Migration

  def change do
    # Grupo de chaves (a "tag"): ex. "Laboratórios" com LAB-101 e LAB-204.
    create table(:grupos_chave, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :nome, :string, null: false
      add :descricao, :string

      timestamps(type: :utc_datetime)
    end

    create unique_index(:grupos_chave, ["lower(nome)"], name: :grupos_chave_nome_index)

    create table(:grupo_chave_chaves, primary_key: false) do
      add :grupo_id, references(:grupos_chave, type: :binary_id, on_delete: :delete_all),
        null: false

      add :chave_id, references(:chaves, type: :binary_id, on_delete: :delete_all), null: false
    end

    create unique_index(:grupo_chave_chaves, [:grupo_id, :chave_id])
    create index(:grupo_chave_chaves, [:chave_id])

    # Tipo de usuário (ex. "Zelador", "Monitor de laboratório"): define o acesso às chaves
    # restritas. Não muda o perfil (login, guarita, admin).
    create table(:tipos_usuario, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :nome, :string, null: false
      add :descricao, :string
      add :acesso_total, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tipos_usuario, ["lower(nome)"], name: :tipos_usuario_nome_index)

    create table(:tipo_usuario_grupos, primary_key: false) do
      add :tipo_id, references(:tipos_usuario, type: :binary_id, on_delete: :delete_all),
        null: false

      add :grupo_id, references(:grupos_chave, type: :binary_id, on_delete: :delete_all),
        null: false
    end

    create unique_index(:tipo_usuario_grupos, [:tipo_id, :grupo_id])
    create index(:tipo_usuario_grupos, [:grupo_id])

    alter table(:usuarios) do
      add :tipo_id, references(:tipos_usuario, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:usuarios, [:tipo_id])
  end
end
