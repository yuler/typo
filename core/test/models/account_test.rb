require "test_helper"

class AccountTest < ActiveSupport::TestCase
  test "reserved slugs are rejected" do
    %w[ downloads releases docs blog sessions install login device onboarding admin ].each do |slug|
      account = Account.new(name: "Reserved", slug: slug)

      assert_not account.valid?, "#{slug} should be reserved"
      assert_includes account.errors[:slug], "is reserved"
    end
  end

  test "regular slugs are allowed" do
    assert Account.new(name: "Alice", slug: "alice").valid?
  end
end
