require "test_helper"

class SessionTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "user_agent_summary correctly identifies macOS desktop app" do
    session = Session.new(user_agent: "Typo Desktop/0.1.0 (macOS)")
    assert_equal "Typo Client on macOS", session.user_agent_summary
  end

  test "user_agent_summary correctly identifies macOS desktop app with hostname" do
    session = Session.new(user_agent: "Typo Desktop/0.1.0 (macOS; MacBook-Pro)")
    assert_equal "Typo Client on macOS (MacBook-Pro)", session.user_agent_summary
  end

  test "desktop_version returns correct desktop version tag" do
    session = Session.new(kind: :desktop, user_agent: "Typo Desktop/0.1.0 (macOS)")
    assert_equal "v0.1.0", session.desktop_version
  end

  test "desktop_version returns nil for web sessions" do
    session = Session.new(kind: :web, user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)")
    assert_nil session.desktop_version
  end

  test "lifecycle changes do not enqueue Turbo broadcast jobs" do
    identity = Identity.create!(email: "session-broadcast-test@example.com")

    assert_no_enqueued_jobs do
      session = identity.sessions.create!(user_agent: "Typo Desktop/0.1.0 (macOS)")
      session.update!(ip_address: "127.0.0.1")
      session.destroy!
    end
  end
end
