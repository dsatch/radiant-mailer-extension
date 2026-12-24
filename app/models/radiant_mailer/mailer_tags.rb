module RadiantMailer
  # The r:mailer tags, from the old lib/mailer_tags.rb. What a visitor sent
  # is escaped wherever it's shown as HTML.
  module MailerTags
    include Radiant::Taggable

    desc %{
      Gives access to the tags for a form that sends an email. It renders nothing itself; use it
      around the tags below, or join their names to it, as in @<r:mailer:form>@.

      The page, or one above it, needs a page part called @mailer@ that says who the email is
      from and who receives it. If either is missing, this tag shows what is wrong instead.

      *Usage:*

      <pre><code><r:mailer:form>
        <r:mailer:text name="name" required="true" />
        <r:mailer:textarea name="message" />
        <r:mailer:submit value="Send" />
      </r:mailer:form></code></pre>

      And in the @mailer@ part:

      <pre><code>subject: From the website
      from: noreply@example.com
      redirect_to: /contact/thank-you
      recipients:
        - one@example.com</code></pre>
    }
    tag "mailer" do |tag|
      config, = tag.locals.page.mailer_config_and_page
      if FormMail.valid_config?(config)
        tag.expand
      else
        "Mailer config is invalid: #{FormMail.config_error_messages(config)}"
      end
    end

    desc %{
      Renders the contained elements only if the visitor has just sent the form and something
      was wrong with it. With the @on@ attribute, only if something was wrong with the field of
      that name.

      *Usage:*

      <pre><code><r:mailer:if_error [on="name"]><r:message /></r:mailer:if_error></code></pre>
    }
    tag "mailer:if_error" do |tag|
      if mail = tag.locals.page.last_mail
        if on = tag.attr['on']
          if error = mail.errors[on]
            tag.locals.error_message = error
            tag.expand
          end
        else
          if mail.failed?
            tag.locals.error_messages = mail.errors
            tag.expand
          end
        end
      end
    end

    desc %{
      Renders the contained elements only if the visitor has just sent the form and nothing was
      wrong with it. With the @on@ attribute, only if nothing was wrong with the field of that
      name. Before the form is sent, it renders nothing.

      *Usage:*

      <pre><code><r:mailer:unless_error [on="name"]>...</r:mailer:unless_error></code></pre>
    }
    tag "mailer:unless_error" do |tag|
      if mail = tag.locals.page.last_mail
        if on = tag.attr['on']
          unless mail.errors[on]
            tag.expand
          end
        else
          unless mail.failed?
            tag.expand
          end
        end
      end
    end

    desc %{
      Renders what was wrong: the message for the field in the @on@ attribute of
      @<r:mailer:if_error>@ or, without one, a list of every field with a problem and its message.

      *Usage:*

      <pre><code><r:mailer:if_error on="email">Your email address <r:message /></r:mailer:if_error></code></pre>
    }
    tag "mailer:if_error:message" do |tag|
      if tag.locals.error_messages
        # The names come from the form; the messages are escaped where they
        # need to be (FormMail), since one from the settings can have HTML.
        items = tag.locals.error_messages.map { |on, err| "<li>#{h(on)} #{err}</li>" }
        "<ul>#{items.join}</ul>"
      else
        tag.locals.error_message
      end
    end

    desc %{
      Renders a form that sends an email. Put the fields, made with the tags below, and a
      @<r:mailer:submit />@ button inside it. Its id is @mailer@ unless you give another.

      *Usage:*

      <pre><code><r:mailer:form [id="contact"] [class="name"]>...</r:mailer:form></code></pre>
    }
    tag "mailer:form" do |tag|
      tag.attr['id'] ||= 'mailer'
      results = []
      action = Radiant::Config['mailer.post_to_page?'] ? tag.locals.page.url : "/pages/#{tag.locals.page.id}/mail##{tag.attr['id']}"
      results << %(<form action="#{action}" method="post" enctype="multipart/form-data" #{mailer_attrs(tag)}>)
      results <<   tag.expand
      results << %(</form>)
      results << %(
  <script type="text/javascript">
    function showSubmitPlaceholder()
    {
      var submitplaceholder = document.getElementById("submit-placeholder-part");
      if (submitplaceholder != null)
      {
        submitplaceholder.style.display="";
      }
    }
  </script>)
      results.flatten.join
    end

    desc %{
      Renders the contained elements only if the visitor has just sent the form and the email was
      sent. It isn't seen if the @mailer@ part has a @redirect_to@ page, since they go there
      instead.

      *Usage:*

      <pre><code><r:mailer:if_success>Thank you for your message.</r:mailer:if_success></code></pre>
    }
    tag "mailer:if_success" do |tag|
      tag.expand if tag.locals.page.last_mail && tag.locals.page.last_mail.sent?
    end

    %w(checkbox date datetime datetime-local email file hidden month number radio range tel text time url week).each do |type|
      desc %{
        Renders an @<input type="#{type}">@ field for a mailer form. The @name@ attribute is
        required.

        * @value@ is what the field starts with
        * @required="true"@ means the form can't be sent without it. It can also be @as_email@, for an email address, or your own message
        * others such as @class@, @id@, @placeholder@ and @size@ are passed on to the field

        If the form is shown again because of an error, a text field has what the visitor
        entered, and the radio buttons and checkboxes they chose are still chosen.

        *Usage:*

        <pre><code><r:mailer:#{type} name="field_name" [value="text"] [required="true"] /></code></pre>
      }
      tag "mailer:#{type}" do |tag|
        raise_error_if_name_missing "mailer:#{type}", tag.attr
        value = tag.attr['value']
        if type == "checkbox"
          tag.attr['checked'] = ("checked" if ticked?(tag, value)) if form_sent?(tag)
        elsif (sent = prior_value(tag))
          # Each radio button keeps its own value, and the one chosen is
          # checked. (The old tag gave them all the value chosen.)
          if type == "radio"
            tag.attr['checked'] = ("checked" if sent == ERB::Util.html_escape_once(value.to_s))
          else
            value = sent
          end
        end
        result = [%(<input type="#{type}" value="#{value}" #{mailer_attrs(tag)} />)]
        add_required(result, tag)
      end
    end

    desc %{
      Renders the button that sends a mailer form. Its words are in the @value@ attribute, or
      else @name@. With @src@, the address of an image, the button is that image.

      *Usage:*

      <pre><code><r:mailer:submit value="Send" [src="/images/send.png"] [class="name"] /></code></pre>
    }
    tag "mailer:submit" do |tag|
      value = tag.attr['value'] || tag.attr['name']
      tag.attr.merge!("name" => "mailer-form-button")
      src = tag.attr['src'] || nil
      if src
        result = [%(<input onclick="showSubmitPlaceholder();" type="image" src="#{src}" value="#{value}" #{mailer_attrs(tag)} />)]
      else
        result = [%(<input onclick="showSubmitPlaceholder();" type="submit" value="#{value}" #{mailer_attrs(tag)} />)]
      end
      result.flatten.join
    end

    desc %{
      Renders the page part called @submit_placeholder@ in a hidden @div@, which appears when the
      visitor sends the form. Use it for a note such as "Sending...". Renders nothing if the page
      has no such part.

      *Usage:*

      <pre><code><r:mailer:submit_placeholder /></code></pre>
    }
    tag "mailer:submit_placeholder" do |tag|
      results = []
      if part(:submit_placeholder)
        results << %Q(<div id="submit-placeholder-part" style="display:none">)
        results << render_part(:submit_placeholder)
        results << %Q(</div>)
      end
      results.flatten.join
    end

    desc %{
      Renders a drop-down list for a mailer form, with a @<r:option />@ tag for each choice. The
      @name@ attribute is required. @required@ and others such as @class@ work as on
      @<r:mailer:text />@.

      *Usage:*

      <pre><code><r:mailer:select name="colour">
        <r:option value="Red" />
        <r:option value="Blue" selected="true" />
      </r:mailer:select></code></pre>
    }
    tag 'mailer:select' do |tag|
      raise_error_if_name_missing "mailer:select", tag.attr
      tag.locals.parent_tag_name = tag.attr['name']
      tag.locals.parent_tag_type = 'select'
      result = [%Q(<select #{mailer_attrs(tag, 'size' => '1')}>)]
      result << tag.expand
      result << "</select>"
      add_required(result, tag)
    end

    desc %{
      Renders a box for longer text in a mailer form. The @name@ attribute is required. What is
      between the tags is what it starts with. It has 5 @rows@ and 35 @cols@ unless you give
      others. @required@ and others such as @class@ work as on @<r:mailer:text />@.

      *Usage:*

      <pre><code><r:mailer:textarea name="message" [rows="5"] [cols="35"] [required="true"]></r:mailer:textarea></code></pre>
    }
    tag 'mailer:textarea' do |tag|
      raise_error_if_name_missing "mailer:textarea", tag.attr
      result =  [%(<textarea #{mailer_attrs(tag, 'rows' => '5', 'cols' => '35')}>)]
      result << (prior_value(tag) || tag.expand)
      result << "</textarea>"
      add_required(result, tag)
    end

    desc %{
      Groups the radio buttons for one question in a mailer form, with a @<r:option />@ tag for
      each. The @name@ attribute is required. It renders only what is inside it, so put a label
      beside each button.

      *Usage:*

      <pre><code><r:mailer:radiogroup name="colour">
        <label><r:option value="Red" /> Red</label>
        <label><r:option value="Blue" checked="true" /> Blue</label>
      </r:mailer:radiogroup></code></pre>
    }
    tag 'mailer:radiogroup' do |tag|
      raise_error_if_name_missing "mailer:radiogroup", tag.attr
      tag.locals.parent_tag_name = tag.attr['name']
      tag.locals.parent_tag_type = 'radiogroup'
      tag.expand
    end

    desc %{
      Renders one choice: a line of the list inside @<r:mailer:select>@, or a radio button inside
      @<r:mailer:radiogroup>@. The choice is in the @value@ attribute, or between the tags. With
      @selected="true"@ or @checked="true"@ it is the one chosen to begin with.

      *Usage:*

      <pre><code><r:mailer:select name="colour"><r:option value="Red" [selected="true"] /></r:mailer:select></code></pre>
    }
    tag 'mailer:option' do |tag|
      if tag.locals.parent_tag_type == 'radiogroup'
        tag.attr['name'] ||= tag.locals.parent_tag_name
      end
      value = (tag.attr['value'] || tag.expand)
      prev_value = prior_value(tag, tag.locals.parent_tag_name)
      checked = tag.attr.delete('selected') || tag.attr.delete('checked')
      selected = prev_value ? prev_value == value : checked

      if tag.locals.parent_tag_type == 'select'
        %(<option value="#{value}"#{%( selected="selected") if selected} #{mailer_attrs(tag)}>#{value}</option>)
      elsif tag.locals.parent_tag_type == 'radiogroup'
        %(<input type="radio" value="#{value}"#{%( checked="checked") if selected} #{mailer_attrs(tag, "id" => tag.attr['name'] + value)} />)
      end
    end

    desc %{
      Cycles through a field that was sent with several values, such as a list of names. The
      @name@ attribute says which. Inside this tag, @<r:mailer:index />@ gives the number of each
      value, starting at 0, and @<r:mailer:get name="name" />@ gives the value or, if each has
      fields of its own, its field of that name. For use in the @email@, @email_html@ and @mailer@
      page parts.

      *Usage:*

      <pre><code><r:mailer:get_each name="guests"><r:mailer:get name="name" /></r:mailer:get_each></code></pre>
    }
    tag 'mailer:get_each' do |tag|
      name = tag.attr['name']
      mail = tag.locals.page.last_mail
      next '' unless mail
      if tag.locals.mailer_element then
        ary=tag.locals.mailer_element
      else
        ary=mail.data[name]
      end
      result=[]
      next '' if ary.blank?

      case ary
        when Array
          ary.each_with_index do |element, idx|
            tag.locals.mailer_key=idx
            tag.locals.mailer_element = element
            result << tag.expand
          end
        else
          ary.each do |key, element|
            tag.locals.mailer_key=key
            tag.locals.mailer_element = element
            result << tag.expand
          end
      end
      result.flatten.join
    end

    desc %{
      Renders three drop-down lists, for the year, month and day, in a mailer form. The @name@
      attribute is required. Options for Rails's @date_select@, such as @start_year@, @end_year@,
      @order@ and @include_blank@, can be given as attributes.

      *Usage:*

      <pre><code><r:mailer:date_select name="arrival" [order="day,month,year"] [start_year="2026"] [include_blank="true"] /></code></pre>
    }
    tag 'mailer:date_select' do |tag|
      raise_error_if_name_missing "mailer:date_select", tag.attr
      name = tag.attr.delete('name')

      options = {}

      tag.attr.each do |k, v|
        if v =~ /(true|false)/
          options[k] = (v == 'true')
        elsif v =~ /\d+/
          options[k] = v.to_i
        elsif k == 'order'
          options[k] = v.split(',').map(&:strip).map(&:to_sym)
        else
          options[k] = v
        end
      end

      options.symbolize_keys!

      ApplicationController.helpers.date_select('mailer', name, options)
    end

    desc %{
      Renders what the visitor entered in the field named in the @name@ attribute. For a file, it
      is the file's name. Without a @name@ it lists everything that was sent. Use it in the
      @email@, @email_html@ and @mailer@ page parts to write the email.

      *Usage:*

      <pre><code><r:mailer:get name="field_name" /></code></pre>
    }

    tag 'mailer:get' do |tag|
      name = tag.attr['name']
      mail = tag.locals.page.last_mail
      next '' unless mail
      element = tag.locals.mailer_element || mail.data
      value = if name.nil?
        FormMail.plain_data(element).to_yaml
      elsif mail.data[name].is_a?(Array)
        mail.data[name].map { |d| d.respond_to?(:original_filename) ? d.original_filename : d.to_s }.to_sentence
      elsif mail.data[name].respond_to?(:original_filename)
        mail.data[name].original_filename
      else
        format_mailer_data(element, name)
      end
      mail.escape(value)
    end

    desc %{
      Renders the number of the current value inside @<r:mailer:get_each>@, starting at 0, or its
      name if the values have names.

      *Usage:*

      <pre><code><r:mailer:get_each name="guests"><r:mailer:index />: <r:mailer:get name="name" /></r:mailer:get_each></code></pre>
    }
    tag 'mailer:index' do |tag|
      h(tag.locals.mailer_key)
    end

    desc %{
      Renders the contained elements only if the field named in the @name@ attribute was sent
      with the form. A text field left blank still counts as sent. With @equals@, only if it had
      exactly that value. For use in the @email@, @email_html@ and @mailer@ page parts.

      *Usage:*

      <pre><code><r:mailer:if_value name="field_name" [equals="value"]>...</r:mailer:if_value></code></pre>
    }
    tag 'mailer:if_value' do |tag|
      name = tag.attr['name']
      eq = tag.attr['equals']
      mail = tag.locals.page.last_mail || tag.globals.page.last_mail
      tag.expand if name && mail && mail.data[name] && (eq.blank? || eq == mail.data[name])
    end

    desc %{
      Renders the contained elements unless the field named in the @name@ attribute was sent with
      the form or, with @equals@, unless it had exactly that value. For use in the @email@,
      @email_html@ and @mailer@ page parts.

      *Usage:*

      <pre><code><r:mailer:unless_value name="field_name" [equals="value"]>...</r:mailer:unless_value></code></pre>
    }
    tag 'mailer:unless_value' do |tag|
      name = tag.attr['name']
      eq = tag.attr['equals']
      mail = tag.locals.page.last_mail || tag.globals.page.last_mail
      tag.expand unless name && mail && mail.data[name] && (eq.blank? || eq == mail.data[name])
    end

    private

    def h(text) = ERB::Util.html_escape(text.to_s)

    def format_mailer_data(element, name)
      return element.to_s unless element.is_a?(Hash)
      data = element[name]
      if Array === data
        data.to_sentence
      elsif date = detect_date(element, name)
        date
      else
        data
      end
    end

    def detect_date(mail, name)
      date_components = (1..3).map { |i| mail["#{name}(#{i}i)"] }
      Date.new(*date_components.map(&:to_i)) if date_components.all?(&:present?)
    rescue Date::Error
      nil
    end

    def prior_value(tag, tag_name=tag.attr['name'])
      if mail = tag.locals.page.last_mail
        value = mail.data[tag_name]
        h(value) unless value.nil? || FormMail.file?(value)
      else
        nil
      end
    end

    # Whether the page is being shown again with what a visitor sent.
    def form_sent?(tag) = tag.locals.page.last_mail&.data.present?

    # Whether the visitor ticked a checkbox: one that isn't ticked isn't
    # sent. Several can share a name ending in "][", which makes a list.
    def ticked?(tag, value)
      sent = tag.locals.page.last_mail.data[tag.attr['name'].delete_suffix("][")]
      Array(sent).any? { h(_1) == ERB::Util.html_escape_once(value.to_s) }
    end

    def mailer_attrs(tag, extras={})
      attrs = {
        'accept' => nil,
        'accesskey' => nil,
        'alt' => nil,
        'autocomplete' => nil,
        'autofocus' => nil,
        'checked' => nil,
        'class' => nil,
        'contextmenu' => nil,
        'dir' => nil,
        'disabled' => nil,
        'height' => nil,
        'hidden' => nil,
        'id' => tag.attr['name'],
        'lang' => nil,
        'max' => nil,
        'maxlength' => nil,
        'min' => nil,
        'pattern' => nil,
        'placeholder' => nil,
        'size' => nil,
        'spellcheck' => nil,
        'step' => nil,
        'style' => nil,
        'tabindex' => nil,
        'title' => nil,
        'width' => nil}.merge(extras)
      result = attrs.sort.collect do |k,v|
        v = (tag.attr[k] || v)
        if k == 'class' && ! tag.attr['required'].blank?
          v = [v, 'required', tag.attr['required']].compact.join(' ')
        end
        next if v.blank?
        %(#{k}="#{v}")
      end.reject{|e| e.blank?}
      result << %(name="mailer[#{tag.attr['name']}]") unless tag.attr['name'].blank?
      result.join(' ')
    end

    def add_required(result, tag)
      result << %(<input type="hidden" name="mailer[required][#{tag.attr['name']}]" value="#{tag.attr['required']}" />) if tag.attr['required']
      result.flatten.join
    end

    def raise_error_if_name_missing(tag_name, tag_attr)
      raise "`#{tag_name}' tag requires a `name' attribute" if tag_attr['name'].blank?
    end
  end
end
