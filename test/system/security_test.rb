require "application_system_test_case"

class SecurityTest < ApplicationSystemTestCase
  test "search highlighting preserves HTML as text" do
    title = 'needle <img src=x onerror="window.highlightXss=true">'
    Post.create!(user: users(:one), slug: "highlight-security", title: title, status: :public)
    visit posts_path(q: { title_or_description_or_slug_or_files_blobs_filename_cont: "needle" })
    assert_selector ".post-title .highlight", text: "needle"
    assert_no_selector ".post-title img", visible: :all
    assert_nil page.evaluate_script("window.highlightXss")
    assert_text title
  end
end
