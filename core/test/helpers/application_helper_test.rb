require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "format_cny formats zero, small amounts, and normal amounts" do
    assert_equal "¥0.00", format_cny(0)
    assert_equal "¥0.0012", format_cny(0.00123)
    assert_equal "¥1.23", format_cny(1.234)
    assert_equal "¥1,234.56", format_cny(1234.56)
  end
end
