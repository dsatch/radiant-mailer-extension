module RadiantMailer
  # The email itself (the old Mailer). A plain and an HTML body are sent as
  # two versions of one message, with any files attached; the old email
  # listed both as separate parts.
  class FormMailer < ActionMailer::Base
    def generic_mail(options)
      limit = options[:filesize_limit] || 0
      Array(options[:files]).each do |file|
        name = file.respond_to?(:original_filename) ? file.original_filename : "file"
        raise "The file #{name} is too large. The maximum size allowed is #{limit} bytes." if limit.positive? && file.size > limit

        attachments[name] = { mime_type: "application/octet-stream", content: file.read }
      end
      headers((options[:headers] || {}).compact_blank)
      plain, html = options[:plain_body], options[:html_body]
      mail(to: options[:recipients], from: options[:from], cc: options[:cc].presence, bcc: options[:bcc].presence,
           subject: options[:subject].to_s, charset: options[:charset] || "utf-8") do |format|
        format.text { render plain: plain.to_s } if plain.present? || html.blank?
        format.html { render html: html.html_safe } if html.present?
      end
    end
  end
end
