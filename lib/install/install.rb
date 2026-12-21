# frozen_string_literal: true

say "Copying binstub"
copy_file "#{__dir__}/bin/koi", "bin/koi"
chmod "bin/koi", 0o755 & ~File.umask, verbose: false

say "Copying migrations"
rails_command "koi:install:migrations", inline: true

say "Scheduling Koi's housekeeping"
recurring_path = File.join(destination_root, "config/recurring.yml")

if !File.exist?(recurring_path)
  say_status :skip, "config/recurring.yml not found: schedule Koi::HousekeepingJob to run daily", :yellow
elsif File.read(recurring_path).include?("Koi::HousekeepingJob")
  say_status :identical, "config/recurring.yml", :blue
else
  # The first top-level key, usually an environment, after any leading comments and blank lines.
  first_environment = /\A(?:[ \t]*(?:#.*)?\n)*[^\s#].*:.*\n/
  recurring         = File.read(recurring_path)
  indent            = recurring[/#{first_environment}(?:[ \t]*\n)*([ \t]+)\S/, 1] || "  "

  insert_into_file "config/recurring.yml", <<~YAML.gsub(/^/, indent), after: first_environment
    koi_housekeeping:
      class: Koi::HousekeepingJob
      schedule: every day at 2am
  YAML
end
