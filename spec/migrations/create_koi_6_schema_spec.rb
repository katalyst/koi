# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CreateKoi6Schema" do
  subject(:migration) do
    require migration_proxy.filename
    migration_proxy.name.constantize.new(migration_proxy.name, migration_proxy.version).tap { |m| m.verbose = false }
  end

  let(:migrations) { ActiveRecord::MigrationContext.new(Koi::Engine.root.join("db/migrate").to_s).migrations }
  let(:migration_proxy) { migrations.sole }
  let(:handler) { ActiveRecord::ConnectionAdapters::ConnectionHandler.new }
  let(:pool) do
    handler.establish_connection({ adapter: "sqlite3", database: File.join(tmpdir, "koi.sqlite3") },
                                 owner_name: "KoiSchemaMigrationSpec")
  end
  let(:tmpdir) { Dir.mktmpdir }
  let(:expected_schema) { Koi::Engine.root.join("spec/fixtures/schema/koi_6.rb").read }
  let(:koi_tables) do
    %w[admin_credentials admin_device_authorizations admin_roles admin_sessions admins url_rewrites well_knowns]
  end

  after do
    handler.clear_all_connections!(:all)
    FileUtils.remove_entry(tmpdir)
  end

  def migrate(direction)
    pool.with_connection { |connection| migration.exec_migration(connection, direction) }
  end

  def tables
    pool.with_connection(&:tables)
  end

  def load_schema(name)
    definition = Koi::Engine.root.join("spec/fixtures/schema/#{name}.rb").read.lines[1...-1].join
    pool.with_connection { |connection| connection.instance_eval(definition) }
  end

  def insert(table, **values)
    pool.with_connection { |connection| connection.insert_fixture(values, table) }
  end

  def rows(table)
    pool.with_connection do |connection|
      connection.select_all("SELECT * FROM #{connection.quote_table_name(table)}").to_a
    end
  end

  # Dumps the Koi tables and their foreign keys in the shape of the schema fixtures.
  def koi_schema
    dump         = ActiveRecord::SchemaDumper.dump(pool, StringIO.new).string
    tables       = dump.to_enum(:scan, /^  create_table "(\w+)".*?^  end\n/m).filter_map do
      Regexp.last_match[0] if koi_tables.include?(Regexp.last_match[1])
    end
    foreign_keys = dump.lines.grep(/^  add_foreign_key "(\w+)"/).select do |line|
      koi_tables.include?(line[/"(\w+)"/, 1])
    end

    <<~RUBY
      ActiveRecord::Schema[#{ActiveRecord::Migration.current_version}].define do
      #{tables.join("\n")}
      #{foreign_keys.join}end
    RUBY
  end

  it "is the only Koi migration" do
    expect(migrations.size).to eq(1)
  end

  it "builds the Koi schema on an empty database" do
    migrate(:up)

    expect(koi_schema).to eq(expected_schema)
  end

  it "changes nothing when run again" do
    migrate(:up)

    expect { migrate(:up) }.not_to(change { koi_schema })
  end

  it "drops every Koi table and leaves other tables alone" do
    pool.with_connection { |connection| connection.create_table(:announcements) }
    migrate(:up)

    migrate(:down)

    expect(tables).to contain_exactly("announcements")
  end

  it "rebuilds the Koi schema after rolling back" do
    migrate(:up)
    migrate(:down)

    migrate(:up)

    expect(koi_schema).to eq(expected_schema)
  end

  context "with a database at the Koi 5.14 schema" do
    let(:koi_5_14_schema) { Koi::Engine.root.join("spec/fixtures/schema/koi_5_14.rb").read }

    before do
      load_schema("koi_5_14")
    end

    it "keeps the existing schema, legacy column shapes included" do
      migrate(:up)

      expect(koi_schema).to eq(koi_5_14_schema)
    end

    it "keeps a row in every Koi table" do
      timestamp = "2026-01-01 00:00:00"
      insert(:admins, id: 1, email: "admin@example.com", password_digest: "digest", otp_secret: "secret")
      insert(:admin_roles, id: 1, slug: "deploy", created_at: timestamp, updated_at: timestamp)
      insert(:admin_credentials, id: 1, admin_id: 1, external_id: "external", public_key: "key",
             created_at: timestamp, updated_at: timestamp)
      insert(:admin_sessions, id: 1, admin_id: 1, ip_address: "127.0.0.1", created_at: timestamp, updated_at: timestamp)
      insert(:admin_device_authorizations, id: 1, admin_user_id: 1, user_code: "ABCD-EFGH",
             created_at: timestamp, updated_at: timestamp)
      insert(:url_rewrites, id: 1, from: "/old", to: "/new")
      insert(:well_knowns, id: 1, name: "security.txt", purpose: "security", content_type: "text/plain",
             content: "Contact: security@example.com", created_at: timestamp, updated_at: timestamp)

      expect { migrate(:up) }.not_to(change { koi_tables.index_with { |table| rows(table) } })
    end

    it "drops only the Koi tables when rolled back" do
      pool.with_connection { |connection| connection.create_table(:announcements) { |t| t.string :title } }
      insert(:announcements, id: 1, title: "Hello")
      migrate(:up)

      migrate(:down)

      aggregate_failures do
        expect(tables).to contain_exactly("announcements")
        expect(rows(:announcements)).to eq([{ "id" => 1, "title" => "Hello" }])
      end
    end
  end
end
