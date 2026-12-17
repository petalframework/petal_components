defmodule PetalComponents.BreadcrumbsTest do
  use ComponentCase
  import PetalComponents.Breadcrumbs

  test "breadcrumbs" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{label: "Link 1", to: "/", icon: "hero-home"}
        ]}
      />
      """)

    assert html =~ "Link 1"
    assert html =~ "<a"
    assert html =~ "href"
    assert html =~ "text-md"
    assert html =~ "hero-home"
    assert has_icon?(html, "hero-home")
  end

  test "breadcrumbs with no label" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{to: "/", icon: "hero-home"}
        ]}
      />
      """)

    assert html =~ "<a"
    assert html =~ "href"
    assert html =~ "text-md"
    assert html =~ "hero-home"
    assert has_icon?(html, "hero-home")
  end

  test "breadcrumb_patch" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{label: "Link 1", to: "/", link_type: "live_patch"}
        ]}
      />
      """)

    assert html =~ "<a"
    assert html =~ "href"
    assert html =~ "patch"
  end

  test "breadcrumb_redirect" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{label: "Link 1", to: "/", link_type: "live_redirect"}
        ]}
      />
      """)

    assert html =~ "<a"
    assert html =~ "href"
    assert html =~ "redirect"
  end

  test "dark mode" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{label: "Link 1", to: "/"}
        ]}
      />
      """)

    assert html =~ "Link 1"
    assert html =~ "<a"
    assert html =~ "href"
    assert html =~ "text-md"
    assert html =~ "pc-breadcrumb"
  end

  test "should include additional assigns" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        custom-attrs="123"
        class="text-md"
        links={[
          %{label: "Link 1", to: "/"}
        ]}
      />
      """)

    assert html =~ ~s{custom-attrs="123"}
  end

  test "render multiple links with default separator" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        class="text-md"
        links={[
          %{label: "Link 1", to: "/"},
          %{label: "Link 2", to: "/"}
        ]}
      />
      """)

    assert html =~ "pc-breadcrumbs__separator-slash"
  end

  test "render multiple links with chevron separator" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs
        separator="chevron"
        class="text-md"
        links={[
          %{label: "Link 1", to: "/"},
          %{label: "Link 2", to: "/"}
        ]}
      />
      """)

    assert html =~ "pc-breadcrumbs__separator-chevron"
    assert has_icon?(html, "hero-chevron-right-solid")
  end

  test "the last crumb is the current page" do
    assigns = %{}

    html =
      rendered_to_string(~H"""
      <.breadcrumbs links={[
        %{label: "Home", to: "/"},
        %{label: "Projects", to: "/projects"}
      ]} />
      """)

    assert html =~ "pc-breadcrumb--current"
    assert html =~ ~s(aria-current="page")
  end

  describe "a crumb with no to" do
    # How your agent often writes the current page: %{label: "Settings"}.
    # It used to raise KeyError on link.to when the page loaded.

    test "as the last crumb is the current page in plain text" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[
          %{label: "Home", to: "/"},
          %{label: "Settings"}
        ]} />
        """)

      doc = LazyHTML.from_fragment(html)
      [last] = doc |> LazyHTML.query(".pc-breadcrumb--text") |> Enum.to_list()

      assert LazyHTML.tag(last) == ["span"]
      assert LazyHTML.text(last) =~ "Settings"
      assert LazyHTML.attribute(last, "aria-current") == ["page"]
      assert LazyHTML.attribute(last, "href") == []

      assert last |> LazyHTML.attribute("class") |> hd() |> String.split() ==
               ~w(pc-breadcrumb pc-breadcrumb--text pc-breadcrumb--current)

      # The crumb before it is still a link, and not the current page.
      [home] = doc |> LazyHTML.query("a.pc-breadcrumb") |> Enum.to_list()
      assert LazyHTML.attribute(home, "href") == ["/"]
      assert LazyHTML.attribute(home, "aria-current") == []
    end

    test "in the middle is plain text and not the current page" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[
          %{label: "Home", to: "/"},
          %{label: "Archive"},
          %{label: "2026", to: "/archive/2026"}
        ]} />
        """)

      doc = LazyHTML.from_fragment(html)
      [middle] = doc |> LazyHTML.query(".pc-breadcrumb--text") |> Enum.to_list()

      assert LazyHTML.tag(middle) == ["span"]
      assert LazyHTML.text(middle) =~ "Archive"
      assert LazyHTML.attribute(middle, "aria-current") == []

      assert middle |> LazyHTML.attribute("class") |> hd() |> String.split() ==
               ~w(pc-breadcrumb pc-breadcrumb--text)

      assert doc |> LazyHTML.query("a.pc-breadcrumb") |> Enum.count() == 2
      assert doc |> LazyHTML.query("a.pc-breadcrumb--current") |> Enum.count() == 1
    end

    test "to: nil renders like a missing to" do
      assigns = %{}

      missing =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{label: "Home", to: "/"}, %{label: "Settings"}]} />
        """)

      nil_to =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{label: "Home", to: "/"}, %{label: "Settings", to: nil}]} />
        """)

      assert nil_to == missing
      assert nil_to =~ ~s(<span class="pc-breadcrumb pc-breadcrumb--text pc-breadcrumb--current")
    end

    test "with only an icon renders the icon in a span" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{icon: "hero-home"}]} />
        """)

      doc = LazyHTML.from_fragment(html)
      [crumb] = doc |> LazyHTML.query("span.pc-breadcrumb--text") |> Enum.to_list()

      assert LazyHTML.attribute(crumb, "aria-current") == ["page"]
      assert crumb |> LazyHTML.query("span.hero-home.pc-breadcrumb-icon") |> Enum.count() == 1
      assert doc |> LazyHTML.query("a") |> Enum.empty?()
    end

    test "takes link_class, after the library's classes" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs
          link_class="text-blue-500 font-semibold"
          links={[%{label: "Home", to: "/"}, %{label: "Archive"}, %{label: "Settings"}]}
        />
        """)

      classes =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("span.pc-breadcrumb--text")
        |> LazyHTML.attribute("class")
        |> Enum.map(&String.split/1)

      assert classes == [
               ~w(pc-breadcrumb pc-breadcrumb--text text-blue-500 font-semibold),
               ~w(pc-breadcrumb pc-breadcrumb--text pc-breadcrumb--current text-blue-500 font-semibold)
             ]
    end

    test "with link_type button is still plain text" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{label: "Home", to: "/"}, %{label: "Settings", link_type: "button"}]} />
        """)

      doc = LazyHTML.from_fragment(html)

      assert doc |> LazyHTML.query("button") |> Enum.empty?()
      assert doc |> LazyHTML.query("span.pc-breadcrumb--text") |> LazyHTML.text() =~ "Settings"
    end

    test "has a span, not a div, as its inner wrapper" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{label: "Home", to: "/"}, %{label: "Settings"}]} />
        """)

      doc = LazyHTML.from_fragment(html)

      # A span may not hold a div. A link crumb keeps its div, as before.
      assert doc |> LazyHTML.query("span.pc-breadcrumb--text > span.flex") |> Enum.count() == 1
      assert doc |> LazyHTML.query("span.pc-breadcrumb--text div") |> Enum.empty?()
      assert doc |> LazyHTML.query("a.pc-breadcrumb > div.flex") |> Enum.count() == 1
    end

    test "with no link_class has no trailing space in its class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{label: "Home", to: "/"}, %{label: "Archive"}, %{label: "Settings"}]} />
        """)

      assert html =~ ~s(<span class="pc-breadcrumb pc-breadcrumb--text">)

      assert html =~
               ~s(<span class="pc-breadcrumb pc-breadcrumb--text pc-breadcrumb--current" aria-current="page">)
    end
  end

  describe "a crumb that is not a map with atom keys" do
    # These raised on 4.19.0 too, with a KeyError, a FunctionClauseError or
    # an UndefinedFunctionError that did not say which keys a crumb takes.
    # Now the message does.

    test "a string raises ArgumentError saying what a crumb is" do
      assigns = %{}

      error =
        assert_raise ArgumentError, fn ->
          rendered_to_string(~H"""
          <.breadcrumbs links={[%{label: "Home", to: "/"}, "Settings"]} />
          """)
        end

      assert error.message =~ "<.breadcrumbs>"
      assert error.message =~ ~s(cannot render the crumb "Settings")
      assert error.message =~ "a map with atom keys"
      assert error.message =~ ":label and/or :icon"
      assert error.message =~ ":to, :link_type and :icon_class"
    end

    test "a keyword list raises ArgumentError" do
      assigns = %{}

      error =
        assert_raise ArgumentError, fn ->
          rendered_to_string(~H"""
          <.breadcrumbs links={[[label: "Home", to: "/"]]} />
          """)
        end

      assert error.message =~ ~s([label: "Home", to: "/"])
      assert error.message =~ "a map with atom keys"
    end

    test "a map with string keys raises ArgumentError instead of rendering an empty crumb" do
      assigns = %{}

      error =
        assert_raise ArgumentError, fn ->
          rendered_to_string(~H"""
          <.breadcrumbs links={[%{"label" => "Home", "to" => "/"}]} />
          """)
        end

      assert error.message =~ ~s(%{"label" => "Home", "to" => "/"})
      assert error.message =~ "a map with atom keys"
    end

    test "an empty map raises ArgumentError" do
      assigns = %{}

      assert_raise ArgumentError, ~r/a map with atom keys/, fn ->
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{}]} />
        """)
      end
    end

    test "a label with a string-keyed to raises instead of dropping the link" do
      assigns = %{}

      error =
        assert_raise ArgumentError, fn ->
          rendered_to_string(~H"""
          <.breadcrumbs links={[%{:label => "Home", "to" => "/"}]} />
          """)
        end

      assert error.message =~ ~s(cannot render the crumb %{:label => "Home", "to" => "/"})
      assert error.message =~ "a map with atom keys"
    end

    test "a struct that is not a crumb raises ArgumentError" do
      assigns = %{}

      error =
        assert_raise ArgumentError, fn ->
          rendered_to_string(~H"""
          <.breadcrumbs links={[URI.parse("/projects")]} />
          """)
        end

      assert error.message =~ "cannot render the crumb %URI{"
      assert error.message =~ "a map with atom keys"
    end
  end

  describe "a crumb with nothing to show" do
    # These did not raise on 4.19.0, so they still do not.

    test "to with no label or icon still renders an empty link" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{to: "/"}]} />
        """)

      doc = LazyHTML.from_fragment(html)
      [link] = doc |> LazyHTML.query("a.pc-breadcrumb") |> Enum.to_list()

      assert LazyHTML.attribute(link, "href") == ["/"]
      assert String.trim(LazyHTML.text(link)) == ""
    end

    test "to: nil with no label or icon renders an empty text crumb" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[%{to: nil}]} />
        """)

      doc = LazyHTML.from_fragment(html)
      [crumb] = doc |> LazyHTML.query("span.pc-breadcrumb--text") |> Enum.to_list()

      assert LazyHTML.attribute(crumb, "aria-current") == ["page"]
      assert String.trim(LazyHTML.text(crumb)) == ""
      assert doc |> LazyHTML.query("a") |> Enum.empty?()
    end
  end

  describe "link crumbs render exactly what 4.19.0 rendered" do
    # Each string below is what origin/main's breadcrumbs.ex (4.19.0)
    # rendered for the same call, whitespace included, captured from that
    # module. A crumb with a to must keep rendering these bytes, so an
    # app's tests and snapshots that match on them do not change. If a
    # LiveView update changes them, check that 4.19.0's module renders the
    # same new bytes before updating a string here.

    @plain_then_current Enum.join(
                          [
                            ~S|<nav class="pc-breadcrumbs " aria-label="Breadcrumbs">|,
                            "  ",
                            "    ",
                            "",
                            ~S|    <a href="/" class="pc-breadcrumb">|,
                            "  ",
                            ~S|      <div class="flex items-center gap-2">|,
                            "        ",
                            "        ",
                            "          Home",
                            "        ",
                            "      </div>",
                            "    ",
                            "</a>",
                            "  ",
                            "    ",
                            ~S|      <div aria-hidden="true" class="pc-breadcrumbs__separator-slash ">/</div>|,
                            "    ",
                            "",
                            ~S|    <a href="/projects" class="pc-breadcrumb pc-breadcrumb--current" aria-current="page">|,
                            "  ",
                            ~S|      <div class="flex items-center gap-2">|,
                            "        ",
                            "        ",
                            "          Projects",
                            "        ",
                            "      </div>",
                            "    ",
                            "</a>",
                            "  ",
                            "</nav>"
                          ],
                          "\n"
                        )

    @icon_live_patch Enum.join(
                       [
                         ~S|<nav class="pc-breadcrumbs " aria-label="Breadcrumbs">|,
                         "  ",
                         "    ",
                         "",
                         ~S|    <a href="/" data-phx-link="patch" data-phx-link-state="push" class="pc-breadcrumb font-semibold text-sm">|,
                         "  ",
                         ~S|      <div class="flex items-center gap-2">|,
                         "        ",
                         ~S|          <span class="hero-home pc-breadcrumb-icon size-4"></span>|,
                         "        ",
                         "        ",
                         "          Home",
                         "        ",
                         "      </div>",
                         "    ",
                         "</a>",
                         "  ",
                         "    ",
                         ~S|      <div class="pc-breadcrumbs__separator-chevron ">|,
                         ~S|  <span class="hero-chevron-right-solid pc-breadcrumbs__separator-chevron__icon" aria-hidden="true"></span>|,
                         "</div>",
                         "    ",
                         "",
                         ~S|    <a href="/projects" data-phx-link="patch" data-phx-link-state="push" class="pc-breadcrumb pc-breadcrumb--current font-semibold text-sm" aria-current="page">|,
                         "  ",
                         ~S|      <div class="flex items-center gap-2">|,
                         "        ",
                         "        ",
                         "          Projects",
                         "        ",
                         "      </div>",
                         "    ",
                         "</a>",
                         "  ",
                         "</nav>"
                       ],
                       "\n"
                     )

    test "a plain link, then the current page as a link" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs links={[
          %{label: "Home", to: "/"},
          %{label: "Projects", to: "/projects"}
        ]} />
        """)

      assert html == @plain_then_current
    end

    test "an icon, live_patch, the chevron separator and link_class" do
      assigns = %{}

      html =
        rendered_to_string(~H"""
        <.breadcrumbs
          separator="chevron"
          link_class="font-semibold text-sm"
          links={[
            %{label: "Home", icon: "hero-home", icon_class: "size-4", to: "/", link_type: "live_patch"},
            %{label: "Projects", to: "/projects", link_type: "live_patch"}
          ]}
        />
        """)

      assert html == @icon_live_patch
    end
  end
end
