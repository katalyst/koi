# frozen_string_literal: true

require "etc"
require "thor"

module Koi
  class Commands < Thor
    def self.exit_on_failure?
      true
    end

    class Admin < Thor
      def self.exit_on_failure?
        true
      end

      desc "create", "Create an admin and print their first invitation link"
      long_desc <<~DESC
        Creates an admin and prints an invitation link for them. In development, with neither option,
        the admin is you: your login name at katalyst.com.au, with your account's full name.
      DESC
      option :name, type: :string, aliases: :n, desc: "Admin's name"
      option :email, type: :string, aliases: :e, desc: "Admin's email address"
      def create
        Rails.application.require_environment!

        admin_user = ::Admin::User.new(name: options[:name], email: options[:email])

        if Rails.env.local? && admin_user.name.blank? && admin_user.email.blank?
          developer        = Etc.getpwuid
          admin_user.email = "#{developer.name}@katalyst.com.au"
          admin_user.name  = developer.gecos
        end

        raise Thor::Error, "Name is required (-n NAME)" if admin_user.name.blank?
        raise Thor::Error, "Email is required (-e EMAIL)" if admin_user.email.blank?
        raise Thor::Error, "Admin #{admin_user.email} already exists" if ::Admin::User.exists?(email: admin_user.email)
        raise Thor::Error, admin_user.errors.full_messages.to_sentence unless admin_user.save

        say "Created admin user #{admin_user.name} <#{admin_user.email}>"
        print_link(admin_user.invitations.create!)
      end

      desc "invite EMAIL", "Print an invitation link for an active admin"
      def invite(email)
        Rails.application.require_environment!

        admin_user = ::Admin::User.with_archived.find_by(email:)
        raise Thor::Error, "No admin with email #{email}" unless admin_user
        raise Thor::Error, "#{email} can't sign in" unless admin_user.can_sign_in?

        print_link(admin_user.invitations.create!)
      end

      desc "list", "List active admins with their passkeys and last sign-in"
      def list
        Rails.application.require_environment!

        ::Admin::User.alphabetical.includes(:credentials).each do |admin_user|
          passkeys  = admin_user.credentials.size
          signed_in = admin_user.last_sign_in_at&.to_fs(:short) || "never"

          say "#{admin_user.name} <#{admin_user.email}>, " \
              "#{passkeys} #{'passkey'.pluralize(passkeys)}, " \
              "last signed in #{signed_in}"
        end
      end

      no_commands do
        def print_link(invitation)
          say "Invitation link: #{link_for(invitation.generate_token_for(:sign_in))}"
          say "Works once, until #{invitation.expires_at.to_fs(:short)}"
        end

        # A full URL when the app has a default URL host, otherwise a path.
        def link_for(token)
          Rails.application.routes.url_helpers.admin_session_invitation_url(token)
        rescue ArgumentError
          Rails.application.routes.url_helpers.admin_session_invitation_path(token)
        end
      end
    end

    desc "admin COMMAND", "Create admins and make invitation links for them"
    subcommand "admin", Admin
  end
end

Koi::Commands.start(ARGV)
