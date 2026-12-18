# frozen_string_literal: true

say "Copying binstub"
copy_file "#{__dir__}/bin/koi", "bin/koi"
chmod "bin/koi", 0o755 & ~File.umask, verbose: false

say "Copying migrations"
rails_command "koi:install:migrations", inline: true
