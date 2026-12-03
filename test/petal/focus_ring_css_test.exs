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

    # One entry per CSS rule: the statements written directly inside the
    # same block, joined. Two rules that share a selector stay apart.
    blocks =
      statements
      |> Enum.filter(&match?([{:style, _, _} | _], Enum.reverse(&1.stack)))
      |> Enum.group_by(fn st -> hd(Enum.reverse(st.stack)) end)
      |> Enum.map(fn {{:style, prelude, line}, sts} ->
        {prelude |> String.replace(~r/\s+/, " ") |> String.trim(), line,
         Enum.map_join(sts, "\n", & &1.text)}
      end)
      |> Enum.sort_by(&elem(&1, 1))

    %{rules: rules, blocks: blocks, statements: statements}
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

  # A button keeps the browser's outline beside the house ring. The ring is
  # easy for an app to lose on a button without meaning to, and the outline
  # is then the only focus sign left. Measured in Chrome before 4.19.0 went
  # out, with the outline hidden on .pc-button: a white button on a
  # bg-primary-600 band changed no pixel by 3 to 1 on focus (4.18.1: 563),
  # and on Petal Pro 4.5.2 a button with `ring-1 ring-white/30` in its class
  # changed no pixel at all (4.18.0: 565).
  @hides_outline ~r/(^|[\s:!])outline-(hidden|none|0)!?(?=\s|;|$)|outline(-style|-width)?\s*:/

  for {name, root} <- [{"button", ".pc-button"}, {"icon button", ".pc-icon-button"}] do
    test "the #{name} rings and never hides the browser outline",
         %{rules: rules, statements: statements} do
      root = unquote(root)
      base = rule_body(rules, root)

      assert has_utility?(base, "focus-visible:ring-2")
      assert has_utility?(base, "focus-visible:ring-primary-500")
      refute base =~ "ring-primary-500/"

      # Any rule that names the root or one of its modifiers, anywhere in its
      # selector and at any nesting level: a colour or size modifier sits on
      # the same element, so a hide there is the same hide. The composed
      # button group styles its children, which are these buttons, through
      # `.pc-button-group > :where(*)`, so its child rules count too. (The
      # legacy group's own buttons, .pc-button-group__button, are another
      # element and hid their outline in 4.18 as well.) A rule that reaches a
      # button through an ancestor or a bare tag is beyond a scan by name.
      names_root = ~r/#{Regex.escape(root)}(-bg)?(--[\w-]+)?(?![\w-])|\.pc-button-group\s*>/

      hiders =
        for st <- statements,
            selector = st |> Css.selectors() |> Enum.join(" ") |> String.replace(~r/\s+/, " "),
            selector =~ names_root,
            st.text =~ @hides_outline,
            uniq: true,
            do: selector

      assert hiders == [], "#{root} hides the browser outline: #{inspect(hiders)}"
    end
  end

  describe "the classes the library writes on a button" do
    import Phoenix.Component, only: [sigil_H: 2]
    import Phoenix.LiveViewTest, only: [rendered_to_string: 1]
    import PetalComponents.Button

    # An outline utility in the component's own class list would land in the
    # app's utilities layer and hide the outline whatever the stylesheet
    # says. The attr values come from the components' own declarations, so a
    # new colour, variant or size is covered without touching this test.
    test "none is an outline utility" do
      button_classes =
        for color <- attr_values(:button, :color),
            variant <- attr_values(:button, :variant),
            size <- attr_values(:button, :size) do
          assigns = %{color: color, variant: variant, size: size}

          root_classes(
            rendered_to_string(~H"""
            <.button color={@color} variant={@variant} size={@size} label="Save" />
            """)
          )
        end

      button_extras =
        for radius <- attr_values(:button, :radius),
            link_type <- attr_values(:button, :link_type),
            icon_placement <- attr_values(:button, :icon_placement),
            {loading, disabled, icon, with_icon} <- [
              {false, false, nil, false},
              {true, true, "hero-home", true}
            ] do
          assigns = %{
            radius: radius,
            link_type: link_type,
            icon_placement: icon_placement,
            loading: loading,
            disabled: disabled,
            icon: icon,
            with_icon: with_icon
          }

          root_classes(
            rendered_to_string(~H"""
            <.button
              radius={@radius}
              link_type={@link_type}
              to="/"
              loading={@loading}
              disabled={@disabled}
              icon={@icon}
              icon_placement={@icon_placement}
              with_icon={@with_icon}
              label="Save"
            />
            """)
          )
        end

      icon_button_classes =
        for color <- attr_values(:icon_button, :color),
            size <- attr_values(:icon_button, :size),
            radius <- attr_values(:icon_button, :radius),
            link_type <- attr_values(:icon_button, :link_type),
            {loading, disabled, tooltip} <- [{false, false, nil}, {true, true, "Home"}] do
          assigns = %{
            color: color,
            size: size,
            radius: radius,
            link_type: link_type,
            loading: loading,
            disabled: disabled,
            tooltip: tooltip
          }

          root_classes(
            rendered_to_string(~H"""
            <.icon_button
              color={@color}
              size={@size}
              radius={@radius}
              link_type={@link_type}
              to="/"
              loading={@loading}
              disabled={@disabled}
              tooltip={@tooltip}
            >
              <span>x</span>
            </.icon_button>
            """)
          )
        end

      classes = Enum.uniq(List.flatten([button_classes, button_extras, icon_button_classes]))

      # The lists are not empty by accident: both roots and a known class of
      # each kind were seen.
      for known <-
            ~w(pc-button pc-button--primary pc-button--danger-outline pc-button--xl pc-button--radius-full pc-button--loading pc-button--disabled pc-button--with-icon pc-icon-button pc-icon-button--radius-full) do
        assert known in classes, "#{known} was never rendered: #{inspect(classes)}"
      end

      # Not a plain match on "outline": the outline variant's own classes
      # (pc-button--danger-outline) hold the word.
      assert Enum.filter(classes, &(&1 =~ ~r/(^|:)outline-(none|hidden|0)$/)) == []
    end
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

  # A light or soft alert is a -100 fill in light mode, where the house ring
  # measured 3.00 to 1 on the light danger alert: primary-700 rings there.
  # Not primary-600: that is the solid primary button's own fill, so the ring
  # would merge with it. In dark a light alert is a -200 fill (gray-900
  # reads) and a soft alert a dark tint, where primary-500 reads.
  @alert_action_rings [
    {"dark", ["ring-white"]},
    {"light", ["ring-primary-700", "dark:ring-gray-900"]},
    {"soft", ["ring-primary-700", "dark:ring-primary-500"]}
  ]

  test "buttons in an alert's actions ring in a colour that reads there", %{rules: rules} do
    for {tone, utilities} <- @alert_action_rings, utility <- utilities do
      wanted = alert_action_selectors(tone)

      matching =
        for {selector, text} <- rules,
            list = split_selectors(selector),
            Enum.all?(wanted, &(&1 in list)),
            do: text

      assert length(matching) == 1,
             "want one rule grouping the five #{tone} alert action selectors: #{inspect(matching)}"

      assert Enum.any?(matching, &has_utility?(&1, utility)),
             "the #{tone} alert action rule does not apply #{utility}: #{inspect(matching)}"
    end
  end

  # The overlay arrows sit on the slide image, where no one ring colour reads
  # on every photo: a gray-900 band against the white glass button and a
  # white ring outside it, so one of the two always reads.
  test "the carousel's overlay arrows ring in two tones", %{rules: rules} do
    body = rule_body(rules, ".pc-carousel__button--overlay")

    for utility <- [
          "focus:outline-hidden",
          "focus-visible:ring-2",
          "focus-visible:ring-white",
          "focus-visible:ring-offset-2",
          "focus-visible:ring-offset-gray-900"
        ] do
      assert has_utility?(body, utility), "the overlay arrow has no #{utility}: #{body}"
    end

    refute body =~ "ring-primary", "the overlay arrow still rings primary: #{body}"

    # The button is light glass in both themes, so the ring is the same in
    # both: a dark: ring or offset colour would undo the dark band in dark.
    refute body =~ ~r/dark:\S*ring/, "the overlay ring is the same in both themes: #{body}"

    others =
      for {selector, text} <- rules,
          selector != ".pc-carousel__button--overlay",
          String.contains?(selector, ".pc-carousel__button--overlay"),
          text =~ ~r/(^|\s)(\S+:)?ring(-|\s|;|$)/,
          do: {selector, text}

    assert others == [], "another overlay arrow rule sets a ring: #{inspect(others)}"
  end

  # The resting halo marks the error; on focus the ring turns solid danger.
  # Where a light halo sits under the ring, the light ring is danger-600:
  # danger-500 measured 2.77 to 1 against the halo it replaces (600 computes
  # about 3.5). The combo box control has no halo, so 500 clears 3 to 1 there.
  # The dark focus pairs win over the resting dark halo under an :is() dark
  # variant too, where source order would otherwise decide.
  @error_rings [
    {".pc-form-field-wrapper--error .pc-combo-box__control", "focus-within", "500", [], []},
    {".pc-form-field-wrapper--error input", "focus-visible", "600",
     ["dark:focus-visible:ring-danger-500"], ["ring-danger-500/20", "dark:ring-danger-500/25"]},
    {".pc-form-field-wrapper--error .pc-input-group", "focus-within", "600",
     ["dark:focus-within:ring-danger-500"], ["ring-danger-500/20", "dark:ring-danger-500/25"]}
  ]

  test "focused error rings are solid danger", %{rules: rules} do
    for {wanted, variant, stop, dark_pairs, resting} <- @error_rings do
      body =
        Enum.join(
          for({selector, text} <- rules, wanted in split_selectors(selector), do: text),
          "\n"
        )

      assert body != "", "no rule for #{wanted}"

      assert has_utility?(body, "#{variant}:ring-danger-#{stop}"),
             "#{wanted} has no #{variant}:ring-danger-#{stop}: #{body}"

      if stop == "600" do
        refute has_utility?(body, "#{variant}:ring-danger-500"),
               "#{wanted} rings danger-500 over its halo in light: #{body}"
      end

      refute body =~ ~r/focus-(visible|within):ring-danger-\d+\//,
             "#{wanted} has a faded focused danger ring: #{body}"

      for utility <- dark_pairs ++ resting do
        assert has_utility?(body, utility), "#{wanted} has no #{utility}: #{body}"
      end
    end
  end

  # A ring width utility in any variant: ring, ring-1, ring-2. ring-0 and
  # ring-offset-* draw nothing.
  @ring_width ~r/(^|\s)(\S*:)?ring(-[12])?(?=\s|;|$)/
  @outline_none ~r/(^|\s)(\S*:)?outline-none(?=\s|;|$)/

  test "a ring never sits beside outline-none", %{blocks: blocks} do
    # outline-none has no forced-colours part, so in Windows High Contrast,
    # where the box-shadow ring is dropped, such a control shows nothing.
    # outline-hidden leaves a transparent outline the browser repaints.
    offenders =
      for {selector, line, body} <- blocks,
          body =~ @ring_width,
          body =~ @outline_none,
          do: {line, selector}

    assert offenders == [], "rings beside outline-none: #{inspect(offenders)}"
  end

  # The ring is drawn on an element other than the focused one, so the
  # focused element's own outline is elsewhere or hidden. Each of these rules
  # carries outline-hidden under its own focus condition, so a forced-colours
  # outline appears on the element that rings. {selector, its focus variant}
  @away_rings [
    {".pc-switch__fake-input", "peer-focus-visible"},
    {".pc-input-group", "focus-within"},
    {".pc-combo-box__control", "focus-within"},
    {".pc-otp__slot--active", nil},
    {".pc-radio-card__input:focus-visible ~ .pc-radio-card__fake-input", nil},
    {".pc-rating__item:has(.pc-rating__input:focus-visible)", nil},
    {".pc-scheme-segmented__option:has(:focus-visible)", nil},
    {".pc-toggle-group__item:has(.pc-toggle-group__input:focus-visible)", nil},
    {".pc-code__radio:focus-visible + .pc-code__tab", nil},
    {".pc-code:has(.pc-code__expand:focus-visible) .pc-code__peek-btn", nil},
    {".pc-file-upload__zone:has(.pc-file-upload__input:focus-visible)", nil},
    {".pc-file-upload__grid:has(> .pc-file-upload__input:focus-visible) .pc-file-upload__tile--add",
     nil},
    {".pc-chat__composer-attach:has(input:focus-visible)", nil},
    {".pc-questionnaire__scale-step:has(.pc-questionnaire__scale-input:focus-visible)", nil},
    {".pc-tree__item:focus-visible > .pc-tree__row", nil},
    {".pc-range-input:focus-visible::-webkit-slider-thumb", nil},
    {".pc-dual-range__thumb:focus-visible::-webkit-slider-thumb", nil},
    {".pc-slider__input:focus-visible::-webkit-slider-thumb", nil}
  ]

  # A focused element whose base rule already hid the outline (it did in
  # 4.18 too): the :focus-visible rule that rings carries outline-hidden, so
  # forced colours still get an outline.
  @raw_focus_rings [
    ".pc-resizable__handle:focus-visible:not([data-pc-pointer-focus])"
  ]

  # Focused elements (ten rules, eleven controls) that ring and keep the
  # browser's outline, as they did in 4.18. Two of the attachment controls,
  # the row and the image, sit inside the user's chat bubble,
  # which is filled with primary-600: the primary ring cannot be seen there,
  # and the outline is the focus sign.
  @rings_beside_the_outline [
    ".pc-chat__citation:focus-visible",
    ".pc-chat__sources-row:focus-visible",
    ".pc-chat__source-link:focus-visible",
    ".pc-chat__sources-more-summary:focus-visible",
    ".pc-chat__attachment-remove:focus-visible",
    ".pc-chat__attachment-image:focus-visible",
    ".pc-chat__attachment-row:focus-visible",
    ".pc-chat__tool-panel-summary:focus-visible",
    ".pc-chat__tool-summary:focus-visible",
    ".pc-questionnaire__submit:focus-visible, .pc-questionnaire__skip:focus-visible"
  ]

  test "focused chat and questionnaire controls ring and keep the browser outline",
       %{blocks: blocks, statements: statements} do
    for selector <- @rings_beside_the_outline do
      bodies = for {^selector, _line, body} <- blocks, body =~ @ring_width, do: body
      assert bodies != [], "no ring rule for #{selector}"
      assert Enum.all?(bodies, &has_utility?(&1, "ring-primary-500")), inspect(bodies)

      # Every rule on any of the selector's elements, at any nesting level,
      # forced colours included (the tool summary's outline-offset there
      # moves its outline inside and hides nothing, so it does not match).
      for single <- split_selectors(selector) do
        element = String.replace_suffix(single, ":focus-visible", "")
        names = ~r/#{Regex.escape(element)}(?![\w-])/

        hiders =
          for st <- statements,
              resolved = st |> Css.selectors() |> Enum.join(" ") |> String.replace(~r/\s+/, " "),
              resolved =~ names,
              st.text =~ @hides_outline,
              uniq: true,
              do: {resolved, st.text}

        assert hiders == [], "#{element} hides the browser outline: #{inspect(hiders)}"
      end
    end
  end

  test "rings drawn away from the focused element keep a forced-colours outline",
       %{blocks: blocks} do
    for {selector, variant} <- @away_rings ++ Enum.map(@raw_focus_rings, &{&1, nil}) do
      bodies = for {^selector, _line, body} <- blocks, body =~ @ring_width, do: body
      assert bodies != [], "no ring rule for #{selector}"

      # A raw outline-hidden is only right where the selector holds the focus
      # condition. On a base rule it would box the control at rest in forced
      # colours, so a rule with a focus variant needs the variant form.
      wanted = if variant, do: "#{variant}:outline-hidden", else: "outline-hidden"

      assert Enum.all?(bodies, &has_utility?(&1, wanted)),
             "#{selector} has no #{wanted}: #{inspect(bodies)}"

      if variant do
        refute Enum.any?(bodies, &has_utility?(&1, "outline-hidden")),
               "#{selector} has a raw outline-hidden: #{inspect(bodies)}"
      end
    end

    # The tree's li goes the other way: a transparent outline there would box
    # the whole expanded subtree in forced colours. The row carries it.
    li = for {".pc-tree__item:focus", _line, body} <- blocks, do: body
    assert li != [], "no rule for .pc-tree__item:focus"
    assert Enum.all?(li, &has_utility?(&1, "outline-none")), inspect(li)
    refute Enum.any?(li, &has_utility?(&1, "outline-hidden")), inspect(li)
  end

  # These fill a clipped parent edge to edge: the tool summary its
  # overflow-hidden card, the scale step its overflow-hidden row. A ring
  # outside the box was cut to corner ticks, and the transparent outline
  # outline-hidden leaves in forced colours (2px out) was clipped to one
  # side. Both are drawn inside.
  @clipped_rings [
    ".pc-chat__tool-summary:focus-visible",
    ".pc-questionnaire__scale-step:has(.pc-questionnaire__scale-input:focus-visible)"
  ]

  test "a ring that fills a clipped parent is drawn inside it",
       %{blocks: blocks, statements: statements} do
    for selector <- @clipped_rings do
      bodies = for {^selector, _line, body} <- blocks, body =~ @ring_width, do: body
      assert bodies != [], "no ring rule for #{selector}"

      assert Enum.all?(bodies, &has_utility?(&1, "ring-inset")),
             "#{selector} rings outside its clipped parent: #{inspect(bodies)}"

      inset =
        for st <- statements,
            {:style, ^selector, _} <- [List.last(st.stack)],
            Enum.any?(st.stack, &match?({:at, "@media (forced-colors: active)", _}, &1)),
            do: st.text

      assert "outline-offset: -2px" in inset,
             "#{selector} has no forced-colours outline inside its box: #{inspect(inset)}"
    end
  end

  defp attr_values(component, attr) do
    PetalComponents.Button.__components__()[component].attrs
    |> Enum.find(&(&1.name == attr))
    |> then(& &1.opts[:values])
  end

  # The class list of the first .pc-button or .pc-icon-button in the markup.
  defp root_classes(html) do
    [class | _] =
      html
      |> LazyHTML.from_fragment()
      |> LazyHTML.query(".pc-button, .pc-icon-button")
      |> LazyHTML.attribute("class")

    String.split(class)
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
