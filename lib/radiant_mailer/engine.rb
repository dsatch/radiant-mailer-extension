require "action_mailer/railtie"
require "radiant/extension"

module RadiantMailer
  # The mailer extension as a Radiant extension (Rails engine): forms on
  # Radiant pages that send an email.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Mailer"
    description    "Provides support for email forms and generic mailing functionality."
    version        RadiantMailer::VERSION
    url            "https://github.com/dsatch/radiant-mailer-extension"

    # Where the extension reaches into Radiant:
    # - ::Page gains the r:mailer tags (MailerTags), and sends a form
    #   posted to its own address (MailerProcess);
    # - MailController is a ::SiteController, so the pages it shows get the
    #   site's own checks.
    initializer "radiant_mailer.routes" do |app|
      app.routes.prepend do
        post "pages/:page_id/mail", to: "radiant_mailer/mail#create", as: :page_mail
      end
      # Radiant answers only GET at a page's address. This is for forms
      # when the mailer.post_to_page? setting is on.
      app.routes.append do
        form = ->(request) { request.request_parameters.key?("mailer") && ::Radiant::Config["mailer.post_to_page?"] }
        post "/", to: "site#show_page", constraints: form
        post "*url", to: "site#show_page", constraints: form
      end
    end

    config.to_prepare do
      ::Page.include(MailerTags) unless ::Page < MailerTags
      ::Page.prepend(MailerProcess) unless ::Page < MailerProcess
    end
  end
end
