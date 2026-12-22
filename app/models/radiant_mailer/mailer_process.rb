module RadiantMailer
  # What ::Page gains to receive a form (the old MailerProcess).
  module MailerProcess
    attr_accessor :last_mail

    # If configured to do so, receive and send a form posted to the page.
    def process(request, response)
      if last_mail.nil? && ::Radiant::Config["mailer.post_to_page?"] && request.post? && request.request_parameters.key?("mailer")
        mail, config = receive_mail(request, response)
        process_mail(mail, config)
        if mail.deliver
          if config[:redirect_to].present?
            response.status = 302
            response.location = config[:redirect_to]
            return response.body = ""
          end

          # Clear out the data and errors so the form isn't populated, but
          # keep the success status around.
          mail.data.clear
          mail.errors.clear
        end
      end
      super
    end

    # The email for a posted form, and its settings.
    def receive_mail(request, response)
      self.request, self.response = request, response
      config, part_page = mailer_config_and_page
      part_page.request, part_page.response = request, response
      mail = FormMail.new(part_page, config, request.request_parameters["mailer"])
      self.last_mail = part_page.last_mail = mail
      [mail, config]
    end

    # The settings in the page's mailer part, or else in the nearest page
    # above that has one, and the page they're from. The part's Radius tags
    # are rendered first. An unreadable part gives no settings, which
    # r:mailer reports; so does one using r:mailer itself, which was an
    # endless loop.
    def mailer_config_and_page
      page = self
      page = page.parent until page.part(:mailer) || page.parent.nil?
      [page.own_mailer_config, page]
    end

    protected

    def own_mailer_config
      return {}.with_indifferent_access if @reading_mailer_config

      @reading_mailer_config = true
      config = YAML.safe_load(render_part(:mailer), permitted_classes: [Symbol, Date, Time], aliases: true)
      (config.is_a?(Hash) ? config : {}).with_indifferent_access
    rescue Psych::Exception => e
      Rails.logger.warn "Mailer part of page #{id} can't be read: #{e.message}"
      {}.with_indifferent_access
    ensure
      @reading_mailer_config = false
    end

    private

    # Hook here to do additional things, like check a CAPTCHA
    def process_mail(mail, config); end
  end
end
