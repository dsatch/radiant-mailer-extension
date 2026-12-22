module RadiantMailer
  # A posted form and the email it makes (the old Mail, a name the mail
  # library uses now): checks it by the settings, and sends it.
  class FormMail
    attr_reader :page, :config, :data, :errors

    LINKS = /www|&amp;|http:|mailto:|bcc:|href|cc:|multipart|\[url|Content-Type:/i
    LINKS_MESSAGE = %q(must not contain the following text: "www", "&amp;amp;", "http:", "mailto:", "bcc:", "href", "multipart", "[url", or "Content-Type:").freeze

    def initialize(page, config, data)
      @page = page
      @config = config.with_indifferent_access
      @data = (data.is_a?(Hash) ? data : {}).with_indifferent_access
      # Which fields are needed comes from the settings, or else from the
      # form itself, where a visitor can change it.
      posted = @data.delete(:required)
      @required_posted = !@config.key?(:required)
      @required = @required_posted ? posted : @config[:required]
      @required = nil unless @required.is_a?(Hash)
      @errors = {}
    end

    def self.valid_config?(config) = config_errors(config).empty?

    def self.config_errors(config)
      %w[recipients from].each_with_object({}) do |field, errors|
        errors[field] = "is required" if config[field].blank? && config["#{field}_field"].blank?
      end
    end

    def self.config_error_messages(config)
      config_errors(config).sort.map { |field, message| "'#{field}' #{message}" }.to_sentence
    end

    def valid?
      return @valid if defined?(@valid)

      @valid = true
      check_addresses
      check_required
      check_links
      check_left_blank
      check_blocked_words
      @valid
    end

    def from = config[:from].presence || field(:from_field)

    # A list, or addresses separated by commas.
    def recipients
      list = config[:recipients].presence || field(:recipients_field)
      list = list.to_s.split(",") unless list.is_a?(Array)
      list.map { _1.to_s.strip }
    end

    def reply_to = config[:reply_to].presence || field(:reply_to_field)
    def sender = config[:sender]
    def subject = data[:subject].presence || config[:subject].presence || "Form Mail from #{page.request.host}"
    def cc = field(:cc_field) || config[:cc] || ""

    def files = data.values.flatten.select { FormMail.file?(_1) }
    def self.file?(value) = value.respond_to?(:original_filename) || value.is_a?(StringIO) || value.is_a?(Tempfile)

    # The README always called this max_filesize; the code read
    # filesize_limit. Either works.
    def filesize_limit = (config[:filesize_limit] || config[:max_filesize] || 0).to_i

    def plain_body
      return unless valid?

      @plain_body ||= as_plain_text { page.render_part(page.part(:email) ? :email : :email_plain) }
    end

    def html_body
      return unless valid?

      @html_body ||= page.render_part(:email_html)
    end

    # What a visitor sent, for r:mailer:get: as it is in a plain email,
    # escaped anywhere else, since that's HTML.
    def escape(text) = @plain ? text.to_s : ERB::Util.html_escape(text.to_s)

    # The data as plain hashes and lists, with a file as its name.
    def self.plain_data(value)
      case value
      when Hash then value.to_h { |k, v| [k.to_s, plain_data(v)] }
      when Array then value.map { plain_data(_1) }
      else value.respond_to?(:original_filename) ? value.original_filename : value
      end
    end

    def deliver
      return false unless valid?

      if plain_body.blank? && html_body.blank?
        @plain_body = "The following information was posted:\n#{FormMail.plain_data(data).to_yaml}\n"
      end
      headers = { "Reply-To" => reply_to.presence || from }
      headers.merge!("Return-Path" => sender, "Sender" => sender) if sender.present?
      FormMailer.generic_mail(recipients:, from:, subject:, plain_body:, html_body:, cc:, headers:, files:, filesize_limit:).deliver_now
      @sent = true
    rescue StandardError => e
      Rails.logger.warn "Mailer form on page #{page.id} wasn't sent: #{e.class}: #{e.message}"
      errors["base"] = ERB::Util.html_escape(e.message)
      @sent = false
    end

    def sent? = @sent

    # Not valid, or not sent. (The old tags asked only if it was valid, so
    # when sending failed the visitor saw neither an error nor success.)
    def failed? = !valid? || @sent == false

    private

    def as_plain_text
      @plain = true
      yield
    ensure
      @plain = false
    end

    # The value of the form field a setting names.
    def field(setting) = (data[config[setting]].presence if config[setting].present?)

    def fail(name, message)
      errors[name] = message
      @valid = false
    end

    def check_addresses
      fail("form", "Recipients are required.") if recipients.blank? && !required_field?(config[:recipients_field])
      fail("form", "Recipients are invalid.") if recipients.any? { !valid_email?(_1) }
      fail("form", "From is required.") if from.blank? && !required_field?(config[:from_field])
      fail("form", "From is invalid.") unless valid_email?(from)
    end

    def check_required
      @required&.each do |name, rule|
        rule = rule.to_s
        value = data[name]
        if rule == "as_email"
          fail(name, "invalid email address.") unless valid_email?(value)
        elsif (pattern = rule[%r{/(.*)/}, 1])
          fail(name, "doesn't match regex (#{posted(pattern)})") unless matches?(value, pattern)
        elsif value.blank?
          fail(name, rule.blank? || %w[1 true required not_blank].include?(rule) ? "is required." : posted(rule))
        end
      end
    end

    # A message from the form, not the settings, could be anything a
    # visitor put there.
    def posted(message) = @required_posted ? ERB::Util.html_escape(message) : message

    # The pattern can come from the form too: one that isn't valid, or
    # takes over a second, doesn't match.
    def matches?(value, pattern)
      Regexp.new(pattern, timeout: 1).match?(value.to_s)
    rescue RegexpError
      false
    end

    def check_links
      Array(config[:disallow_links]).each { |name| fail(name, LINKS_MESSAGE) if LINKS.match?(data[name].to_s) }
    end

    def check_left_blank
      name = config[:leave_blank]
      fail(name, "must be left blank.") if name.present? && data[name] != ""
    end

    def check_blocked_words
      words = Array(config[:block_words]).map { _1.to_s.strip }.reject(&:empty?)
      data.each do |label, value|
        text = FormMail.plain_data(value).to_s # lists and file names too
        fail(label.titleize, "is not valid") if words.any? { text.include?(_1) }
      end
    end

    # One address, on one line.
    def valid_email?(email) = email.is_a?(String) && email.match?(/\A[^@\r\n]+@([^@.\r\n]+\.)[^@\r\n]+\z/)
    def required_field?(name) = @required.present? && @required.key?(name.to_s)
  end
end
