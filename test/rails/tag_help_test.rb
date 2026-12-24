require "rails/test_helper"

# The tags' help, shown under Available Tags.
class TagHelpTest < ActiveSupport::TestCase
  TAGS = Radiant::Taggable::Util.tags_in_array(RadiantMailer::MailerTags.instance_methods)

  test "every tag has help that Available Tags can show" do
    TAGS.each do |name|
      help = Page.tag_descriptions[name]
      assert help.present?, "#{name} has no help"
      html = RedCloth.new(Radiant::Taggable::Util.strip_leading_whitespace(help)).tap { _1.hard_breaks = false }.to_html
      # Textile that wasn't understood is left as it was typed.
      left = html.gsub(%r{<code>.*?</code>}m, "")
      refute_match(/@|\*|<r:/, left, name)
    end
  end

  test "the examples use tags there are" do
    known = Page.new.tags
    TAGS.each do |name|
      Page.tag_descriptions[name].scan(/<r:([\w:-]+)/).flatten.each do |used|
        assert known.any? { _1 == used || _1.end_with?(":#{used}") }, "#{name}: r:#{used}"
      end
    end
  end
end
