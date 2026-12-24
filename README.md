# Mailer

Contact and other forms on [Radiant CMS](https://github.com/radiant/radiant)
pages that send an email. This is
[radiant-mailer-extension](https://github.com/radiant/radiant-mailer-extension)
1.0.6 for Radiant on Rails 8, as the gem `radiant_mailer`. The old code is in
`legacy/`.

    gem "radiant_mailer", github: "dsatch/radiant-mailer-extension", branch: "rails8"

It has no tables of its own. Email is sent with the site's Action Mailer
settings.

## Usage

You can define email templates using pages parts (email, and/or email_html).
You configure the recipients and other Mailer settings in a "mailer" part:

    subject: From the website of Whatever
    from: noreply@example.com
    redirect_to: /contact/thank-you
    recipients:
      - one@one.com
      - two@two.com

The following tags are available to help you build the form:

    <r:mailer:form name=""> ... </r:mailer:form>
    <r:mailer:text name="" />
    <r:mailer:checkbox name="" />
    <r:mailer:radio name="" />
    <r:mailer:file name="" />
    <r:mailer:date name="" /> (also datetime, datetime-local, email, hidden,
      month, number, range, tel, time, url and week)
    <r:mailer:radiogroup name=""> ... </r:mailer:radiogroup>
    <r:mailer:select name=""> ... </r:mailer:select>
    <r:mailer:date_select name=""/>
    <r:mailer:textarea name=""> ... </r:mailer:textarea>
    <r:mailer:option name="" />
    <r:mailer:submit name="" />
    <r:mailer:submit_placeholder />

When processing the form (in email and email_html), the following tags are
available:

    <r:mailer:get name="" />
    <r:mailer:get_each name=""> ... </r:mailer:get_each>
      <r:mailer:index />

Simple example of a form:

    <r:mailer:form>
     <r:mailer:hidden name="subject" value="Email from my Radiant site!" /> <br/>
      Name:<br/>
     <r:mailer:text name="name" /> <br/>
      Message:<br/>
     <r:mailer:textarea name="message" /> <br/>
     <r:mailer:submit name="Send" />
    </r:mailer:form>

### Required fields

You can specify fields which must be populated or the form will be invalid and will redisplay the page with an error informing the user to populate those fields.

Simple example of a required field:

    <r:mailer:form>
     ...
      Name:<br/>
     <r:mailer:text name="name" required="true"/> <br/>
     ...
     <r:mailer:submit name="Send" />
    </r:mailer:form>

Simple example of a required field with user-defined message:

    <r:mailer:form>
     ...
      Name:<br/>
     <r:mailer:text name="name" required="should not be blank"/> <br/>
     ...
     <r:mailer:submit name="Send" />
    </r:mailer:form>

You can also specify fields which must be validated 'as_email' (i.e. a@b.com).

Simple example of a required field with email address validation:

    <r:mailer:form>
     ...
      Reply-To:<br/>
     <r:mailer:text name="reply_email" required="as_email"/> <br/>
     ...
     <r:mailer:submit name="Send" />
    </r:mailer:form>

You can also specify fields which must be validated as defined regexp (i.e. /^\d{2}\.\d{2}\.\d{4}\$/ for date dd.mm.yyyy).


Simple example of a required field with regexp validation:

    <r:mailer:form>
     ...
      Birthday:<br/>
     <r:mailer:text name="birthday" required="/^\d{2}\.\d{2}\.\d{4}\$/"/> <br/>
     ...
     <r:mailer:submit name="Send" />
    </r:mailer:form>

Finally, you can put all field validations in the "mailer" part:

    subject: From the website of Whatever
    from: noreply@example.com
    redirect_to: /contact/thank-you
    recipients:
      - one@one.com
    required:
      name: "true"
      email: as_email
      message: "true"

The field names above are "name," "email," and "message." Note the quotation marks around true values. If you do your field validations this way, Mailer will ignore any validations you attempt through your radius tags. This method of validation keeps Mailer from adding hidden inputs to keep track of required fields. See the caveat below.


### Spam blocking

#### No Links

You can specify which fields may not contain anything that looks like a link in the "mailer" part. For example:

    subject: From the website of Whatever
    from: noreply@example.com
    redirect_to: /contact/thank-you
    recipients:
      - one@one.com
    disallow_links:
      - comments
      - questions

The comments and questions fields would throw an error if the user or a spam bot entered the following phrases: "www", "&amp;", "http:", "mailto:", "bcc:", "href", "multipart", "[url", or "Content-Type:".

#### Hidden field must be blank

You can also include one field on your form that must be left blank. If anyone enters something in the field, the field throws an error. The tactic here is to hide the field from human readers, but to leave the field visible to spam bots. Here is how you would edit the "mailer" part to implement this:

    subject: From the website of Whatever
    from: noreply@example.com
    redirect_to: /contact/thank-you
    recipients:
      - one@one.com
    leave_blank: your_field_name

"your_field_name" is the name of the field you want to hide. It is up to you to hide the field when you construct your form. I would recommend against using a traditional hidden input field. Use style="display:none" instead.

#### Blocked Words

You can also add specific words to the mail config, which if present in any of the input fields, will throw an error.  This way if you get hit by a barage of say, 'imabot@spammer.net', you just add that term to the block list.  Here is how you would edit the "mailer" part to implement this:

    subject: From the website of Whatever
    from: noreply@mydomain.com
    redirect_to: /contact/thank-you
    max_filesize: 100000
    recipients:
      - one@one.com
      - two@two.com
    block_words:
      - spammer
      - badword
      - imabot

### File attachments

In many cases it is desirable to limit the maximum size of a file that may be uploaded. This is set as the max_filesize attribute for mailers in the mailer page part. Any file included in the form will have the limit imposed. Following is a simple example mailer part that includes a file size limit of 100,000 bytes:

    subject: From the website of Whatever
    from: noreply@mydomain.com
    redirect_to: /contact/thank-you
    max_filesize: 100000
    recipients:
      - one@one.com
      - two@two.com

The following is a simple form that might be used to submit a file for the above configuration:

    <r:mailer:form name="contact">
        Type your message: <r:mailer:text name="themessage" /> <br/>
        Select a file: <r:mailer:file name="thefile" /> <br/>
        <r:mailer:submit value="submit"/>
    </r:mailer:form>

If a user does not select a file the other form contents will still be e-mailed. The `<r:mailer:get name="foo" />` (with `<r:mailer:file name="foo" />`) will provide the uploaded file name.

If you are using email or email_html parts then the `<r:mailer:get name="" />` tag can be used to retrieve the name of the uploaded file. If no file was uploaded "" will be returned.

### Submit placeholder

If you wish to show that activity is taking place during submission you may use the `<r:mailer:submit_placeholder />` tag in your form. This will insert a hidden div with the contents of the submit_placeholder page part. The div will be displayed when the user clicks any submit button.

### User-provided Configuration

Sometimes, rather than explicitly configuring the recipients and such in the mailer part, you'd rather have them passed in by the person submitting the form. Mailer supports this by allowing you to specify a form field to pull the value from:

    from_field: my_form_field_that_contains_the_from_email_address

Then you just have to add that field to your mailer form and you're all set.

This is supported for the from (from_field), recipients (recipients_field), cc (cc_field) and reply_to (reply_to_field) properties.

**Take care with `recipients_field` and `cc_field`:** anyone can post any address in that field, so your site would send their message to whoever they choose.

### Where forms are sent

A form is posted to `/pages/<page number>/mail`. With the Radiant setting
`mailer.post_to_page?` on, it's posted to the page's own address instead.

## Caveats

* Unless the field checks are in the "mailer" part, they're in the form,
  where a visitor can change them.
* Anyone who can see the page can send the form. There's no limit on how
  often, and no CAPTCHA (`process_mail` is there to add one).
* All the recipients are on one email, and see each other's addresses. It
  isn't a mailing list.

## Changes from the old extension

Pages' tags and settings are the same, and a page's form needs no changes.

Security:

* A form can't be used to see a page. The old address showed any page by its
  number when the email wasn't sent, including drafts and members-only pages.
* What a visitor sends is escaped in pages and in the HTML email; the plain
  email has it as typed. The old tags put it in as it was.
* Addresses must be on one line, so a form can't add headers to the email.
* The "mailer" part is read as plain YAML, which can't create Ruby objects.
* A pattern posted by a visitor has a second to match, and one that isn't
  valid is an error on the field, not an error page.

Fixes:

* `max_filesize`, the setting this README always gave, works. The old code
  read only `filesize_limit`, which works too.
* When an email can't be sent, `r:mailer:if_error` shows why. It showed
  nothing.
* When a form is shown again because of an error, each `r:mailer:radio` keeps
  its own value, and the one chosen stays chosen. They were all given the
  value chosen, so another choice couldn't be sent. Each `r:mailer:checkbox`
  keeps its tick, which was lost.
* Recipients in the settings can be one address, or several with commas.
* A plain and an HTML version are sent as two versions of one email, not one
  after the other.
* `r:mailer` in the "mailer" part, or a part that can't be read, gives
  "Mailer config is invalid" instead of an error page.

For developers: `Mail` is `RadiantMailer::FormMail`, since the mail library
now has that name, `send` is `deliver`, and `Mailer` is
`RadiantMailer::FormMailer`.

The old migration, for pages from before 2009 with the class `MailerPage`,
isn't included.

## Tests

    bundle install
    bundle exec rake

## Acknowledgements

Nathaniel Talbott, Sean Cribbs and Matt McCray wrote the original. Benny Degezelle, Andrew vonderLuft, Jason Taylor, Michael Stalker, Istvan Hoka, Glenn Murray, John Muhl, Jason Stirk, Cristi Duma, Jim Gay and others worked on it after that. Rails 8 version by Dean Satchell.

## Licence

MIT. See [LICENSE](LICENSE).
