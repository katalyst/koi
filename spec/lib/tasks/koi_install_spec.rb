# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "koi:install" do # rubocop:disable RSpec/DescribeClass
  let(:app_root) { Pathname.new(Dir.mktmpdir) }

  after { app_root.rmtree }

  # An app with its own Rakefile and migrations directory, which koi:install treats as Rails.root.
  def stub_app
    app_root.join("Rakefile").write("Rails.application.load_tasks\n")
    app_root.join("db/migrate").mkpath
    allow(Rails).to receive(:root).and_return(app_root)
    allow(ActiveRecord::Tasks::DatabaseTasks).to receive(:migrations_paths).and_return([migrations.to_s])
  end

  # @return [String] what koi:install printed
  def install
    Rails.application.load_tasks unless Rake::Task.task_defined?("koi:install")

    capture = StringIO.new
    stdout  = $stdout
    $stdout = capture
    Rake::Task["koi:install"].execute
    capture.string
  ensure
    $stdout = stdout
    Rake::Task["app:template"].reenable
  end

  def binstub
    app_root.join("bin/koi")
  end

  def migrations
    app_root.join("db/migrate")
  end

  before { stub_app }

  it "writes bin/koi, which hands over to Koi's commands" do
    install

    expect(binstub.read).to eq(<<~RUBY)
      #!/usr/bin/env ruby

      require_relative "../config/application"
      require "koi/commands"
    RUBY
  end

  it "makes bin/koi executable" do
    install

    expect(binstub).to be_executable
  end

  it "copies Koi's migrations into the app", :aggregate_failures do
    output = install

    expect(migrations.children.map { it.basename.to_s }).to contain_exactly(/\A\d+_create_koi6_schema\.koi\.rb\z/)
    expect(output).to include("Copied migration")
  end

  it "copies nothing new when run again", :aggregate_failures do
    install
    copied = migrations.children

    output = install

    expect(migrations.children).to match_array(copied)
    expect(output).not_to include("Copied migration")
    expect(output).to match(/identical\s+bin\/koi/)
  end

  describe "scheduling Koi's housekeeping" do
    let(:recurring) { app_root.join("config/recurring.yml") }

    def schedule(yaml)
      recurring.dirname.mkpath
      recurring.write(yaml)
    end

    def tasks(env)
      YAML.load(recurring.read, aliases: true).fetch(env)
    end

    it "adds the housekeeping job to the first environment, which the others share" do
      schedule(<<~YAML)
        production: &production
          clear_solid_queue_finished_jobs:
            command: "SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)"
            schedule: every hour at minute 12

        staging:
          <<: *production
      YAML

      install

      expect(recurring.read).to eq(<<~YAML)
        production: &production
          koi_housekeeping:
            class: Koi::HousekeepingJob
            schedule: every day at 2am
          clear_solid_queue_finished_jobs:
            command: "SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)"
            schedule: every hour at minute 12

        staging:
          <<: *production
      YAML
    end

    it "skips comments before the first environment" do
      schedule(<<~YAML)
        # examples:
        #   periodic_cleanup:
        #     class: CleanSoftDeletedRecordsJob

        production:
          clear_solid_queue_finished_jobs:
            command: "SolidQueue::Job.clear_finished_in_batches"
            schedule: every hour at minute 12
      YAML

      install

      expect(tasks("production").keys).to eq(%w[koi_housekeeping clear_solid_queue_finished_jobs])
    end

    it "changes nothing when run again", :aggregate_failures do
      schedule(<<~YAML)
        production:
          clear_solid_queue_finished_jobs:
            command: "SolidQueue::Job.clear_finished_in_batches"
            schedule: every hour at minute 12
      YAML
      install
      scheduled = recurring.read

      output = install

      expect(recurring.read).to eq(scheduled)
      expect(output).to match(/identical\s+config\/recurring\.yml/)
    end

    it "leaves an app without config/recurring.yml unscheduled, and says so", :aggregate_failures do
      output = install

      expect(recurring).not_to exist
      expect(output).to include("Koi::HousekeepingJob")
    end
  end

  it "ships in the gem" do
    gemspec = Gem::Specification.load(Koi::Engine.root.join("katalyst-koi.gemspec").to_s)

    expect(gemspec.files).to include("lib/tasks/koi.rake")
  end

  it "leaves koi:install:migrations as its own task" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("koi:install")

    expect(Rake::Task.task_defined?("koi:install:migrations")).to be(true)
  end
end
