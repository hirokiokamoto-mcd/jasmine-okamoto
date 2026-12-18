from sample_script.hello import greet


# テストは AAA（Arrange-Act-Assert）パターンで書く
# - Arrange: テストに必要な入力や前提条件を準備する
# - Act: テスト対象の処理を 1 回だけ実行する
# - Assert: 実行結果が期待どおりかを検証する
def test_greet() -> None:
    # Arrange
    name = "MCD3"
    expected = "Hello, MCD3!"

    # Act
    actual = greet(name)

    # Assert
    assert actual == expected
