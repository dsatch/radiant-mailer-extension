require "rails/test_helper"

# The checks and settings, from the old spec/models/mail_spec.rb.
class FormMailTest < ActiveSupport::TestCase
  FormMail = RadiantMailer::FormMail
  BASE = { recipients: ["foo@bar.com"], from: "foo@baz.com" }.freeze

  setup do
    @page = Page.new(title: "Form", slug: "/", breadcrumb: "Form")
    @page.request = ActionDispatch::TestRequest.create
  end

  def mail(data = { "body" => "Hello, world!" }, **config) = FormMail.new(@page, BASE.merge(config), data)
  def assert_error(name, mail, message = nil)
    refute mail.valid?
    message ? assert_equal(message, mail.errors[name]) : assert(mail.errors[name].present?)
  end

  test "the settings need a from and recipients, or fields for them" do
    refute FormMail.valid_config?("recipients" => "a@b.com")
    refute FormMail.valid_config?("from" => "a@b.com")
    assert FormMail.valid_config?("recipients" => "a@b.com", "from" => "a@b.com")
    assert FormMail.valid_config?("recipients_field" => "to", "from_field" => "from")
    assert_equal "'from' is required", FormMail.config_error_messages("recipients" => "a@b.com")
  end

  test "addresses and the subject come from the settings, or the form's fields" do
    assert_equal ["foo@baz.com", ["foo@bar.com"]], mail.then { [_1.from, _1.recipients] }
    m = mail({ "f" => "r@foo.com", "to" => "a@b.com, c@d.com", "rt" => "s@r.com", "cc" => "cc@r.com" },
             from: nil, from_field: "f", recipients: nil, recipients_field: "to", reply_to_field: "rt", cc_field: "cc")
    assert_equal ["r@foo.com", %w[a@b.com c@d.com], "s@r.com", "cc@r.com"], [m.from, m.recipients, m.reply_to, m.cc]
    assert_equal ["s@r.com", "c@r.com", "x@r.com"], mail(reply_to: "s@r.com", cc: "c@r.com", sender: "x@r.com").then { [_1.reply_to, _1.cc, _1.sender] }
    assert_equal ["Mine", "Ours", "Form Mail from test.host"],
                 [mail({ "subject" => "Mine" }, subject: "Ours"), mail(subject: "Ours"), mail].map(&:subject)
  end

  test "bad or missing addresses" do
    assert mail.valid?
    assert_error "form", mail(recipients: [])
    assert_error "form", mail(recipients: ["sean AT radiant DOT com"])
    assert_error "form", mail(from: nil)
    assert_error "form", mail(from: "sean AT radiant DOT com")
    assert_error "form", mail(from: "ann@example.nz\nBcc: victim@example.nz")
    assert_error "form", mail(recipients: ["ann@example.nz\nBcc: victim@example.nz"])
  end

  test "required fields, from the settings or the form" do
    ["true", true, "1", 1, "required", "not_blank"].each do |rule|
      assert_error "name", mail({}, required: { "name" => rule }), "is required."
      assert_error "name", mail({ "required" => { "name" => rule.to_s } }), "is required."
      assert mail({ "name" => "Ann" }, required: { "name" => rule }).valid?
    end
    assert_error "name", mail({}, required: { "name" => "Say <b>who</b>" }), "Say <b>who</b>"
    assert_error "email", mail({ "email" => "at@.com" }, required: { "email" => "as_email" })
    rule = "/^\\d{2}\\.\\d{2}\\.\\d{4}$/"
    [{ config: { required: { "day" => rule } } }, { data: { "required" => { "day" => rule } } }].each do |where|
      make = ->(day) { mail({ "day" => day }.merge(where[:data] || {}), **(where[:config] || {})) }
      assert_error "day", make.("11.11.11"), "doesn't match regex (^\\d{2}\\.\\d{2}\\.\\d{4}$)"
      assert make.("12.21.1980").valid?
    end
    assert mail({ "required" => { "x" => "true" }, "name" => "Ann" }, required: { "name" => "true" }).valid?, "the settings' list wins"
  end

  test "a pattern from the form can't tie up the server" do
    slow = mail({ "x" => "#{'a' * 40}!", "required" => { "x" => "/^(a|a)*\\1$|^(a+)+$/" } })
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    refute slow.valid?
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 3
  end

  test "spam checks" do
    assert mail({ "trap" => "" }, leave_blank: "trap").valid?
    assert_error "trap", mail({ "trap" => "spam" }, leave_blank: "trap"), "must be left blank."
    ["http://example.com", "www.example.com", "a=4&amp;b=5", '<a href="">', "mailto:", "bcc:", "cc:", "multipart", "[url is", "Content-Type:"].each do |text|
      assert_error "comments", mail({ "comments" => "Spam #{text}" }, disallow_links: ["comments"]), FormMail::LINKS_MESSAGE
    end
    file = Struct.new(:original_filename).new("notes.txt")
    ["a badword", ["ok", "badword"], { "a" => "badword" }].each do |value|
      m = mail({ "comments" => value, "file" => file }, block_words: ["badword"])
      assert_error "Comments", m, "is not valid"
      assert_equal ["Comments"], m.errors.keys
    end
  end

  test "an email that can't be sent leaves its reason" do
    m = mail(sender: "bounce@r.com")
    assert m.deliver && m.sent?
    assert_equal "bounce@r.com", ActionMailer::Base.deliveries.last.return_path
    failing = RadiantMailer::FormMailer.method(:generic_mail)
    RadiantMailer::FormMailer.define_singleton_method(:generic_mail) { |_| raise "Boom!" }
    refute (m = mail).deliver
    assert_equal "Boom!", m.errors["base"]
  ensure
    RadiantMailer::FormMailer.singleton_class.remove_method(:generic_mail) if failing
  end
end
