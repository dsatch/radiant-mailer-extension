require "rails/test_helper"

# The r:mailer tags, from the old spec/lib/mailer_tags_spec.rb.
class TagsTest < ActiveSupport::TestCase
  setup do
    @page = Page.create!(title: "Form", slug: "/", breadcrumb: "Form", status_id: 100)
    @page.parts.create!(name: "mailer", content: { "recipients" => "foo@bar.com", "from" => "baz@noreply.com" }.to_yaml)
    @page.parts.create!(name: "submit_placeholder", content: "sending email...")
    @page.reload
    @page.request = ActionDispatch::TestRequest.create
  end

  def render(text) = @page.send(:parse, text)
  def posted(required: nil, **data)
    config = @page.mailer_config_and_page.first.merge({ required: }.compact)
    @page.last_mail = RadiantMailer::FormMail.new(@page, config, data)
  end
  def assert_renders(expected, text) = assert_equal(expected, render(text))

  test "r:mailer says when the settings are wrong" do
    assert_renders "true", "<r:mailer>true</r:mailer>"
    other = Page.create!(title: "Other", slug: "other", breadcrumb: "Other", status_id: 100)
    assert_equal "Mailer config is invalid: 'from' is required and 'recipients' is required", other.send(:parse, "<r:mailer>true</r:mailer>")
  end

  test "errors and success" do
    all = "<r:mailer:if_error>E</r:mailer:if_error><r:mailer:unless_error>N</r:mailer:unless_error><r:mailer:if_success>S</r:mailer:if_success>"
    assert_renders "", all
    posted("body" => "Hello")
    assert_renders "N", all
    @page.last_mail.deliver
    assert_renders "NS", all
    posted(required: { "email" => "is <b>needed</b>" }).valid?
    assert_renders "E", all
    assert_renders "is <b>needed</b>", '<r:mailer:if_error on="email"><r:message /></r:mailer:if_error>'
    assert_renders "<ul><li>email is <b>needed</b></li></ul>", "<r:mailer:if_error><r:message /></r:mailer:if_error>"
    assert_renders "ok", '<r:mailer:if_error on="name">x</r:mailer:if_error><r:mailer:unless_error on="name">ok</r:mailer:unless_error>'
  end

  test "the form" do
    form = render('<r:mailer:form class="foo" />')
    assert form.start_with?(%(<form action="/pages/#{@page.id}/mail#mailer" method="post" enctype="multipart/form-data" class="foo" id="mailer"></form>))
    Radiant::Config["mailer.post_to_page?"] = true
    assert_includes render("<r:mailer:form />"), %(<form action="/" method="post")
  end

  test "inputs" do
    %w[checkbox date datetime datetime-local email file hidden month number radio range tel text time url week].each do |type|
      assert_renders %(<input type="#{type}" value="" id="foo" name="mailer[foo]" />), "<r:mailer:#{type} name='foo' />"
      assert_renders %(<input type="#{type}" value="bar" class="x" id="foo" name="mailer[foo]" />), "<r:mailer:#{type} name='foo' value='bar' class='x' />"
      assert_renders %(<input type="#{type}" value="" class="required true" id="foo" name="mailer[foo]" /><input type="hidden" name="mailer[required][foo]" value="true" />),
                     "<r:mailer:#{type} name='foo' required='true' />"
      assert_match "`mailer:#{type}' tag requires a `name' attribute", assert_raises(RuntimeError) { render("<r:mailer:#{type} />") }.message
    end
    posted("foo" => "Hello, <world>")
    assert_renders %(<input type="text" value="Hello, &lt;world&gt;" id="foo" name="mailer[foo]" />), "<r:mailer:text name='foo' value='bar' />"
    assert_renders %(<textarea cols="35" id="foo" rows="5" name="mailer[foo]">Hello, &lt;world&gt;</textarea>), '<r:mailer:textarea name="foo">x</r:mailer:textarea>'
  end

  test "buttons and the placeholder" do
    assert_renders %(<input onclick="showSubmitPlaceholder();" type="submit" value="foo" class="bar" id="mailer-form-button" name="mailer[mailer-form-button]" />),
                   "<r:mailer:submit name='foo' class='bar' />"
    assert_renders %(<input onclick="showSubmitPlaceholder();" type="image" src="/img.jpg" value="foo" id="mailer-form-button" name="mailer[mailer-form-button]" />),
                   "<r:mailer:submit src='/img.jpg' value='foo' />"
    assert_renders %(<div id="submit-placeholder-part" style="display:none">sending email...</div>), "<r:mailer:submit_placeholder />"
  end

  test "choices" do
    select = '<r:mailer:select name="foo"><r:option value="bar" selected="selected">bar</r:option><r:option value="baz">baz</r:option></r:mailer:select>'
    radio = '<r:mailer:radiogroup name="foo"><r:option value="bar" selected="selected" /><r:option value="baz" /></r:mailer:radiogroup>'
    assert_renders '<select id="foo" size="1" name="mailer[foo]"><option value="bar" selected="selected" >bar</option><option value="baz" >baz</option></select>', select
    assert_renders '<input type="radio" value="bar" checked="checked" id="foobar" name="mailer[foo]" /><input type="radio" value="baz" id="foobaz" name="mailer[foo]" />', radio
    posted("foo" => "baz")
    assert_renders '<select id="foo" size="1" name="mailer[foo]"><option value="bar" >bar</option><option value="baz" selected="selected" >baz</option></select>', select
    assert_renders '<input type="radio" value="bar" id="foobar" name="mailer[foo]" /><input type="radio" value="baz" checked="checked" id="foobaz" name="mailer[foo]" />', radio
  end

  test "radio buttons keep their own values when the form is shown again" do
    radio = '<r:mailer:radio name="foo" value="Red" checked="checked" /><r:mailer:radio name="foo" value="Black & white" />'
    assert_equal [["Red", true], ["Black & white", false]], buttons(radio)
    posted("other" => "x")
    assert_equal [["Red", true], ["Black & white", false]], buttons(radio)
    posted("foo" => "Black & white")
    assert_equal [["Red", false], ["Black & white", true]], buttons(radio)
    assert_equal [["Black & white", true]], buttons('<r:mailer:radio name="foo" value="Black &amp; white" />')
  end

  test "checkboxes keep their ticks when the form is shown again" do
    box = '<r:mailer:checkbox name="news" value="yes" /><r:mailer:checkbox name="terms" value="ok" checked="checked" />'
    assert_equal [["yes", false], ["ok", true]], buttons(box)
    posted("news" => "yes", "name" => "Ann")
    assert_equal [["yes", true], ["ok", false]], buttons(box), "one unticked isn't sent"
    posted
    assert_equal [["yes", false], ["ok", true]], buttons(box), "once sent, the form starts again"
    posted("days" => ["Mon", "Wed"])
    assert_equal [["Mon", true], ["Tue", false], ["Wed", true]],
                 buttons(%w[Mon Tue Wed].map { %(<r:mailer:checkbox name="days][" value="#{_1}" />) }.join)
    posted("news" => "")
    assert_equal [["", true]], buttons('<r:mailer:checkbox name="news" />')
  end

  def buttons(text) = Nokogiri::HTML5.fragment(render(text)).css("input").map { [_1["value"], _1.key?("checked")] }

  test "dates" do
    html = Nokogiri::HTML5.fragment(render('<r:mailer:date_select name="foo" order="day,year,month" include_blank="true" start_year="2001" end_year="2002" />'))
    assert_equal ["mailer[foo(3i)]", "mailer[foo(1i)]", "mailer[foo(2i)]"], html.css("select").map { _1["name"] }
    assert_equal ["", "2001", "2002"], html.css("select")[1].css("option").map { _1["value"] }
    posted("foo(1i)" => "2008", "foo(2i)" => "10", "foo(3i)" => "29", "bad(1i)" => "2008", "bad(2i)" => "2", "bad(3i)" => "31")
    assert_renders "2008-10-29", '<r:mailer:get name="foo" />'
    assert_renders "", '<r:mailer:get name="bad" />'
  end

  test "values" do
    assert_renders "", '<r:mailer:get name="foo" /><r:mailer:get_each name="foo">x</r:mailer:get_each><r:mailer:if_value name="foo">x</r:mailer:if_value>'
    file = ->(name) { Struct.new(:original_filename).new(name) }
    posted("foo" => "baz", "one" => file.("a.txt"), "many" => [file.("a.txt"), file.("b.txt"), file.("c")],
           "products" => [{ "qty" => 10, "name" => "foo" }, { "qty" => 5, "name" => "bar" }], "qty" => "wrong")
    assert_renders "baz", '<r:mailer:get name="foo" />'
    assert_renders "a.txt|a.txt, b.txt, and c", '<r:mailer:get name="one" />|<r:mailer:get name="many" />'
    assert_renders "010xfoo,15xbar,", '<r:mailer:get_each name="products"><r:index /><r:mailer:get name="qty" />x<r:mailer:get name="name" />,</r:mailer:get_each>'
    assert_renders "ab", '<r:mailer:if_value name="foo">a</r:mailer:if_value><r:mailer:if_value name="foo" equals="x">x</r:mailer:if_value><r:mailer:unless_value name="bar">b</r:mailer:unless_value>'
    posted("foo" => "baz")
    assert_renders "---\nfoo: baz\n", "<r:mailer:get />"
  end
end
