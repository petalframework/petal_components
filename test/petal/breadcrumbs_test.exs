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
    # How your agent usually writes the current page: %{label: "Settings"}.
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
  end
end
