module RadiantMailer
  # Receives a page's form at /pages/:page_id/mail (the old MailController).
  #
  # The page is found by its address, as Radiant's site finds it, so a form
  # can't be used to see a page that isn't published, or that the visitor
  # may not see. The old controller found any page by its id, and showed it
  # when the email couldn't be sent.
  class MailController < ::SiteController
    def create
      page = ::Page.find_by(id: params[:page_id])
      @page = page && find_page(page.path)
      return render(template: "site/not_found", status: :not_found) unless page && @page == page

      @page.pagination_parameters = pagination_parameters
      mail, config = @page.receive_mail(request, response)
      process_mail(mail, config)
      if mail.deliver
        redirect_to config[:redirect_to].presence || "#{@page.url}#mail_sent", allow_other_host: true
      else
        @page.process(request, response)
        self.response_body = response.body
      end
    end

    private

    # Hook here to do additional things, like check a CAPTCHA
    def process_mail(mail, config); end
  end
end
