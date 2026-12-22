require "rails/test_helper"

# Forms posted to the site, by both addresses.
class FormTest < ActionDispatch::IntegrationTest
  CONFIG = { "recipients" => "foo@bar.com", "from" => "baz@noreply.com" }.freeze

  setup do
    @home = page("Home", nil, slug: "/")
    @form = page("Contact", @home, body: <<~HTML, mailer: CONFIG.to_yaml)
      <r:mailer:form><r:mailer:text name="name" required="true" /></r:mailer:form>
      <r:mailer:if_error><r:message /></r:mailer:if_error><r:mailer:if_success>Thanks</r:mailer:if_success>
    HTML
    ActionMailer::Base.deliveries.clear
  end

  def page(title, parent, slug: title.parameterize, status_id: 100, **parts)
    Page.create!(title:, slug:, breadcrumb: title, status_id:, parent:).tap do |page|
      parts.each { |name, content| page.parts.create!(name: name.to_s, content:) }
    end
  end

  def set(page, part, content) = page.parts.find_or_initialize_by(name: part.to_s).update!(content:)
  def config(**more) = set(@form, :mailer, CONFIG.merge(more.stringify_keys).to_yaml)
  def send_form(page = @form, **data) = post("/pages/#{page.id}/mail", params: { mailer: data })
  def sent = ActionMailer::Base.deliveries

  test "the form is drawn, and sends to its own page's number" do
    get "/contact"
    assert_select "form#mailer[method=post][enctype='multipart/form-data'][action='/pages/#{@form.id}/mail#mailer'] input[name='mailer[name]']"
  end

  test "a good form is sent, and goes back to the page" do
    send_form name: "Ann"
    assert_redirected_to "/contact/#mail_sent"
    mail = sent.sole
    assert_equal [["foo@bar.com"], ["baz@noreply.com"], ["baz@noreply.com"]], [mail.to, mail.from, mail.reply_to]
    assert_equal "Form Mail from www.example.com", mail.subject
    assert_equal "The following information was posted:\n---\nname: Ann\n\n", mail.body.decoded.gsub("\r\n", "\n")
  end

  test "a good form goes to the page in the settings" do
    config redirect_to: "/thanks"
    send_form name: "Ann"
    assert_redirected_to "/thanks"
  end

  test "a form with errors isn't sent, and is shown again as it was filled in" do
    config required: { "email" => "as_email" }
    send_form name: "Ann <b>", email: "nope"
    assert_response :success
    assert_empty sent
    assert_select "input[name='mailer[name]'][value=?]", "Ann <b>"
    assert_select "li", "email invalid email address."
  end

  test "a form can be posted to its own page, when the setting is on" do
    post "/contact", params: { mailer: { name: "Ann" } }
    assert_response :not_found
    Radiant::Config["mailer.post_to_page?"] = true
    get "/contact"
    assert_select "form[action='/contact/']"
    post "/contact", params: { mailer: { name: "Ann" } }
    assert_response :success
    assert_match "Thanks", response.body
    assert_select "input[name='mailer[name]'][value='']", 1, "cleared once sent"
    assert_equal 1, sent.size
    config redirect_to: "/thanks"
    post "/contact", params: { mailer: { name: "Ann" } }
    assert_redirected_to "/thanks"
    assert_equal 2, sent.size

    config required: { "name" => "true" }
    send_form name: ""
    assert_equal 2, sent.size, "the other address doesn't send it as well"
    send_form name: "Ann"
    assert_equal 3, sent.size
  end

  test "a page itself sends nothing while the setting is off" do
    form = ActionDispatch::Request.new(Rack::MockRequest.env_for("/contact", method: "POST", params: { mailer: { name: "Ann" } }))
    @form.process(form, ActionDispatch::Response.new)
    assert_empty sent
  end

  test "a page without a mailer part uses the nearest one above" do
    child = page("Branch", @form)
    send_form child, name: "Ann"
    assert_redirected_to "/contact/branch/#mail_sent"
    assert_equal ["foo@bar.com"], sent.sole.to
  end

  test "recipients can be a list or addresses with commas" do
    [%w[a@b.com c@d.com], "a@b.com, c@d.com"].each do |recipients|
      config recipients: recipients
      send_form name: "Ann"
      assert_equal %w[a@b.com c@d.com], sent.last.to
    end
  end

  test "recipients can come from other tags, and all see each other's addresses" do
    group = RadiantReader::Group.create!(name: "Northland")
    2.times { |i| group.readers << RadiantReader::Reader.new(forename: "R#{i}", surname: "X", name: "R#{i} X", email: "r#{i}@example.nz").tap { _1.save!(validate: false) } }
    config recipients: %(<r:group id="#{group.id}"><r:readers:each><r:reader:email />,</r:readers:each></r:group>)
    send_form name: "Ann"
    assert_equal %w[r0@example.nz r1@example.nz], sent.sole.to.sort
  end

  test "the email's own parts are used, both versions in one message" do
    set @form, :email, 'From <r:mailer:get name="name" />'
    set @form, :email_html, '<p>From <r:mailer:get name="name" /></p>'
    send_form name: "Ann & <b>Bo</b>"
    mail = sent.sole
    assert_equal "multipart/alternative", mail.mime_type
    assert_equal "From Ann & <b>Bo</b>", mail.text_part.decoded
    assert_equal "<p>From Ann &amp; &lt;b&gt;Bo&lt;/b&gt;</p>", mail.html_part.decoded
  end

  test "files are attached, up to the limit" do
    file = -> { Rack::Test::UploadedFile.new(StringIO.new("12345"), "text/plain", original_filename: "notes.txt") }
    send_form name: "Ann", attached: file.()
    assert_equal ["notes.txt", "12345"], sent.last.attachments.sole.then { [_1.filename, _1.decoded] }
    assert_match "attached: notes.txt", sent.last.text_part.decoded
    %i[max_filesize filesize_limit].each do |setting|
      config setting => 4
      assert_no_difference(-> { sent.size }) { send_form name: "Ann", attached: file.() }
      assert_select "li", /The file notes.txt is too large. The maximum size allowed is 4 bytes./
    end
  end

  test "a page with no settings, or unreadable ones, sends nothing and says so" do
    ["", "a: b: c", "just text", "--- !ruby/object:Object {}"].each do |content|
      set @form, :mailer, content
      send_form name: "Ann"
      assert_response :success
      assert_match "Mailer config is invalid: 'from' is required and 'recipients' is required", response.body
    end
    set @form, :mailer, "recipients: a@b.com\nfrom: <r:mailer:get name='name' />"
    get "/contact"
    assert_response :success
    assert_match "Mailer config is invalid", response.body, "r:mailer in the settings isn't an endless loop"
    assert_empty sent
  end

  test "a form posted with nothing, or something odd, isn't an error page" do
    config required: { "name" => "true" }
    [{}, { mailer: "text" }, { mailer: ["a"] }, { mailer: { required: "x" } }].each do |params|
      post "/pages/#{@form.id}/mail", params: params
      assert_response :success
    end
    assert_empty sent
    set @form, :mailer, CONFIG.to_yaml
    send_form name: "Ann", required: "x"
    assert_equal 1, sent.size
  end

  test "a form that couldn't be sent isn't tried again as its page is shown" do
    Radiant::Config["mailer.post_to_page?"] = true
    tries = 0
    RadiantMailer::FormMailer.define_singleton_method(:generic_mail) { |_| tries += 1; raise "Boom!" }
    send_form name: "Ann"
    assert_match "Boom!", response.body
    assert_equal 1, tries
  ensure
    RadiantMailer::FormMailer.singleton_class.remove_method(:generic_mail)
  end

  test "nothing a visitor sends is shown as HTML" do
    set @form, :body, <<~HTML
      <r:mailer><r:if_error><r:message /></r:if_error><r:if_error on="name"><r:message /></r:if_error>
      <r:get name="name" /><r:get /><r:get_each name="list"><r:index /><r:get /></r:get_each></r:mailer>
    HTML
    evil = "<script>alert(1)</script>"
    [evil, "/#{evil}/", "/(/"].each do |rule|
      send_form name: evil, list: { evil => evil }, required: { "other" => rule, evil => rule, "name" => "/#{evil}x/" }
      assert_response :success
      refute_includes response.body, "<script>"
      assert_includes response.body, "&lt;script&gt;"
    end
    assert_empty sent
  end

  test "a visitor can't put more headers or addresses in the email" do
    config from_field: "email", from: nil
    send_form name: "Ann", email: "ann@example.nz\nBcc: victim@example.nz"
    assert_empty sent
    send_form name: "Ann", email: "ann@example.nz", subject: "Hi\r\nBcc: victim@example.nz"
    assert_nil sent.sole.bcc
    assert_equal ["foo@bar.com"], sent.sole.destinations
  end

  test "a page that isn't published can't be seen through its form" do
    draft = page("Draft", @home, status_id: 1, body: "SECRET", mailer: CONFIG.to_yaml)
    send_form draft, required: { "x" => "true" }
    assert_response :not_found
    refute_includes response.body, "SECRET"
    post "/pages/0/mail", params: { mailer: { name: "Ann" } }
    assert_response :not_found
  end

  test "a members-only page can't be seen, or used, through its form" do
    set @form, :body, "SECRET"
    @form.groups << RadiantReader::Group.create!(name: "Council")
    send_form name: "", required: { "name" => "true" }
    assert_redirected_to %r{/account/login}
    send_form name: "Ann"
    assert_empty sent
  end
end
