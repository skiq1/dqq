require "test_helper"

class DependencyUpgradeTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @post = posts(:one)
  end

  test "countless pagination returns thirty posts and a next page" do
    61.times { |i| Post.create!(user: users(:one), title: "Page #{i}", slug: "page-#{i}", status: :public) }
    get posts_url
    assert_response :success
    assert_select ".post-card", count: 30
    assert_select "turbo-frame#pagination", count: 1
    get posts_url(format: :turbo_stream, page: 2)
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-frame#pagination" do |frames|
      assert_includes frames.first["src"], "page=3"
    end
  end

  test "filename search remains available with restricted blob associations" do
    @post.files.attach(io: StringIO.new("test content"), filename: "upgrade-search.txt", content_type: "text/plain")
    get posts_url, params: { q: { title_or_description_or_slug_or_files_blobs_filename_cont: "upgrade-search" } }
    assert_response :success
    assert_includes response.body, "upgrade-search.txt"
  end

  test "Devise accepts existing credentials" do
    post user_session_url, params: { user: { email: users(:one).email, password: "1234567890" } }
    assert_response :redirect
    follow_redirect!
    assert_select "a[href=?]", edit_user_registration_path
  end

  test "anonymous visitors cannot download private or expired posts" do
    @post.update!(status: :private)
    get download_post_as_zip_url(@post)
    assert_redirected_to root_url
    @post.update!(status: :public, expires_at: 1.hour.ago)
    get download_post_as_zip_url(@post)
    assert_redirected_to root_url
  end

  test "private redirect posts cannot bypass visibility through their slug" do
    @post.update!(status: :private, redirect_url: "https://example.com")
    get post_by_slug_url(@post.slug)
    assert_redirected_to root_url
  end

  test "health route is not swallowed by the slug route" do
    get rails_health_check_url
    assert_response :success
  end

  test "anonymous visitors cannot change pin status" do
    get unpin_post_url(@post)
    assert_redirected_to new_user_session_url
  end

  test "ZIP downloads require the password and work after verification" do
    @post.update!(status: :unlisted, password: "secret-password")
    @post.files.attach(io: StringIO.new("archive content"), filename: "archive.txt", content_type: "text/plain")
    get download_post_as_zip_url(@post)
    assert_redirected_to post_password_url(@post)
    post verify_post_password_url(@post), params: { password: "secret-password" }
    get download_post_as_zip_url(@post)
    assert_response :success
    assert_equal "application/zip", response.media_type
    Zip::File.open_buffer(response.body) do |zip|
      assert_equal "archive content", zip.read("archive.txt")
    end
  end
end
