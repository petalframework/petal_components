defmodule PetalComponents.FocusRingCssTest do
  use ExUnit.Case, async: true

  alias PetalComponents.Check.Css

  # The house focus ring is solid primary-500 (guides/design.md section 6).
  # At half strength it measured under 3 to 1 against the page in both
  # themes. These tests read assets/default.css with comments stripped, so a
  # comment that quotes the old recipe does not count.

  @app_root Path.expand("../..", __DIR__)

  setup_all do
    css = File.read!(Path.join(@app_root, "assets/default.css"))
    {:ok, %{statements: statements}} = Css.parse(css)

    rules =
      for st <- statements do
        selector =
          st
          |> Css.selectors()
          |> List.last("")
          |> String.replace(~r/\s+/, " ")
          |> String.trim()

        {selector, st.text}
      end

    %{rules: rules}
  end

  # The one rule allowed a faded primary ring: it marks the message being
  # edited, it is not a focus ring.
  @state_marker ".pc-chat__row--editing .pc-chat__bubble"

  test "no focus ring is a fraction of primary", %{rules: rules} do
    faded =
      for {selector, text} <- rules,
          text =~ ~r/ring-primary-500\/\d/,
          selector != @state_marker,
          do: {selector, text}

    assert faded == [], "faded primary rings: #{inspect(faded)}"

    assert Enum.any?(rules, fn {selector, text} ->
             selector == @state_marker and text =~ "ring-primary-500/40"
           end),
           "the chat editing bubble's marker ring is gone; update this test"

    mixed_shadows =
      for {selector, text} <- rules,
          text =~ ~r/^box-shadow\s*:/,
          text =~ "color-mix(in oklab, var(--color-primary-500)",
          do: {selector, text}

    assert mixed_shadows == [], "faded primary box-shadow rings: #{inspect(mixed_shadows)}"
  end

  @moz_thumbs [
    ".pc-range-input:focus-visible::-moz-range-thumb",
    ".pc-dual-range__thumb:focus-visible::-moz-range-thumb",
    ".pc-slider__input:focus-visible::-moz-range-thumb"
  ]

  test "the Firefox thumbs ring solid", %{rules: rules} do
    for thumb <- @moz_thumbs do
      shadows =
        for {^thumb, text} <- rules,
            text =~ ~r/^box-shadow\s*:/,
            do: String.replace(text, ~r/\s+/, " ")

      assert shadows == ["box-shadow: 0 0 0 2px var(--color-primary-500)"],
             "#{thumb} box-shadow: #{inspect(shadows)}"
    end
  end
end
