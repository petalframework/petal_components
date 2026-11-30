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

  test "the button rule hides the browser outline under its ring", %{rules: rules} do
    body = rule_body(rules, ".pc-button")

    assert has_utility?(body, "focus:outline-hidden")
    assert has_utility?(body, "focus-visible:ring-2")
    assert has_utility?(body, "focus-visible:ring-primary-500")
    refute body =~ "ring-primary-500/"
  end

  test "the icon button carries the house ring", %{rules: rules} do
    body = rule_body(rules, ".pc-icon-button")

    assert has_utility?(body, "focus:outline-hidden")
    assert has_utility?(body, "focus-visible:ring-2")
    assert has_utility?(body, "focus-visible:ring-primary-500")
    refute body =~ "ring-primary-500/"
  end

  test "controls that hid the outline with no ring now ring", %{rules: rules} do
    for selector <- [".pc-stepper__item-content", ".pc-chat__composer-input"] do
      body = rule_body(rules, selector)

      assert has_utility?(body, "focus-visible:ring-2"), "#{selector} has no focus-visible:ring-2"

      assert has_utility?(body, "focus-visible:ring-primary-500"),
             "#{selector} has no focus-visible:ring-primary-500"
    end

    refute rule_body(rules, ".pc-chat__composer-input") =~ "outline-none"
  end

  test "the alert dismiss ring reads on its alert", %{rules: rules} do
    body = rule_body(rules, ".pc-alert__dismiss-button")

    assert body =~ "focus-visible:ring-current"
    assert body =~ "focus-visible:opacity-100"
    refute body =~ "ring-primary-500"
  end

  @alert_colours ~w(info success warning danger gray)

  defp alert_action_selectors(tone) do
    for colour <- @alert_colours do
      ".pc-alert--#{colour}-#{tone} .pc-alert__actions :is(.pc-button, .pc-icon-button):focus-visible"
    end
  end

  test "buttons in an alert's actions ring in a colour that reads there", %{rules: rules} do
    for {tone, utility} <- [{"dark", "ring-white"}, {"light", "dark:ring-gray-900"}] do
      wanted = alert_action_selectors(tone)

      matching =
        for {selector, text} <- rules,
            list = split_selectors(selector),
            Enum.all?(wanted, &(&1 in list)),
            do: text

      assert matching != [], "no rule groups the five #{tone} alert action selectors"

      assert Enum.any?(matching, &(&1 =~ ~r/(^|\s)#{Regex.escape(utility)}(\s|;|$)/)),
             "the #{tone} alert action rule does not apply #{utility}: #{inspect(matching)}"
    end
  end

  # The resting halo marks the error; on focus the ring turns solid danger.
  # The dark focus pairs win over the resting dark halo under an :is() dark
  # variant too, where source order would otherwise decide.
  @error_rings [
    {".pc-form-field-wrapper--error .pc-combo-box__control", "focus-within", [], []},
    {".pc-form-field-wrapper--error input", "focus-visible",
     ["dark:focus-visible:ring-danger-500"], ["ring-danger-500/20", "dark:ring-danger-500/25"]},
    {".pc-form-field-wrapper--error .pc-input-group", "focus-within",
     ["dark:focus-within:ring-danger-500"], ["ring-danger-500/20", "dark:ring-danger-500/25"]}
  ]

  test "focused error rings are solid danger", %{rules: rules} do
    for {wanted, variant, dark_pairs, resting} <- @error_rings do
      body =
        Enum.join(
          for({selector, text} <- rules, wanted in split_selectors(selector), do: text),
          "\n"
        )

      assert body != "", "no rule for #{wanted}"

      assert has_utility?(body, "#{variant}:ring-danger-500"),
             "#{wanted} has no #{variant}:ring-danger-500: #{body}"

      refute body =~ ~r/focus-(visible|within):ring-danger-500\//,
             "#{wanted} has a faded focused danger ring: #{body}"

      for utility <- dark_pairs ++ resting do
        assert has_utility?(body, utility), "#{wanted} has no #{utility}: #{body}"
      end
    end
  end

  defp has_utility?(body, utility) do
    body =~ ~r/(^|\s)#{Regex.escape(utility)}(\s|;|$)/
  end

  defp rule_body(rules, wanted) do
    bodies = for {^wanted, text} <- rules, do: text
    assert bodies != [], "no rule for #{wanted}"
    Enum.join(bodies, "\n")
  end

  # Splits a selector list on its top-level commas, so the comma inside
  # :is(...) stays with its selector.
  defp split_selectors(prelude) do
    {parts, current, _depth} =
      prelude
      |> String.graphemes()
      |> Enum.reduce({[], "", 0}, fn
        ",", {parts, current, 0} -> {[current | parts], "", 0}
        "(", {parts, current, d} -> {parts, current <> "(", d + 1}
        ")", {parts, current, d} -> {parts, current <> ")", d - 1}
        c, {parts, current, d} -> {parts, current <> c, d}
      end)

    Enum.reverse([current | parts])
    |> Enum.map(&(&1 |> String.replace(~r/\s+/, " ") |> String.trim()))
  end
end
