defmodule PetalComponents.BreadcrumbsRootTagTest do
  # A new Phoenix 1.8 app sets `config :phoenix_live_view,
  # root_tag_attribute: "phx-r"`, and HEEx then adds phx-r to every literal
  # root tag of a template when the template compiles. This library's own
  # config never sets it, so the golden tests in breadcrumbs_test.exs
  # cannot see a change that drops phx-r from a link crumb (a literal tag
  # turned into a component call does that). These tests compile
  # breadcrumbs.ex again with the attribute on, as such an app would.
  #
  # async: false because the attribute is a global setting read at
  # compile time: ExUnit runs sync modules after every async one, so no
  # other test compiles a template while it is set.
  use ExUnit.Case, async: false

  @source Path.expand("../../lib/petal_components/breadcrumbs.ex", __DIR__)
  @copy PetalComponents.BreadcrumbsRootTagCopy

  if Version.match?(to_string(Application.spec(:phoenix_live_view, :vsn)), "< 1.2.0") do
    @moduletag skip: "root_tag_attribute needs phoenix_live_view 1.2 or later"
  end

  setup_all do
    unless Code.ensure_loaded?(@copy) do
      previous = Application.fetch_env(:phoenix_live_view, :root_tag_attribute)
      Application.put_env(:phoenix_live_view, :root_tag_attribute, "phx-r")

      try do
        @source
        |> File.read!()
        |> String.replace(
          "defmodule PetalComponents.Breadcrumbs do",
          "defmodule #{inspect(@copy)} do"
        )
        |> Code.compile_string(@source)
      after
        case previous do
          {:ok, value} -> Application.put_env(:phoenix_live_view, :root_tag_attribute, value)
          :error -> Application.delete_env(:phoenix_live_view, :root_tag_attribute)
        end
      end
    end

    :ok
  end

  defp render(assigns) do
    @copy
    |> apply(:breadcrumbs, [Map.put(assigns, :__changed__, nil)])
    |> Phoenix.LiveViewTest.rendered_to_string()
  end

  describe "with root_tag_attribute set, link crumbs render what 4.19.0 rendered" do
    # Each string is what origin/main's breadcrumbs.ex (4.19.0) rendered
    # for the same call when compiled the same way (phx-r on for the
    # breadcrumbs module only, Link and Icon as this library compiles
    # them). The inner div of every link crumb carries phx-r.

    @plain_then_current Enum.join(
                          [
                            ~S|<nav phx-r class="pc-breadcrumbs " aria-label="Breadcrumbs">|,
                            "  ",
                            "    ",
                            "",
                            ~S|    <a href="/" class="pc-breadcrumb">|,
                            "  ",
                            ~S|      <div phx-r class="flex items-center gap-2">|,
                            "        ",
                            "        ",
                            "          Home",
                            "        ",
                            "      </div>",
                            "    ",
                            "</a>",
                            "  ",
                            "    ",
                            ~S|      <div phx-r aria-hidden="true" class="pc-breadcrumbs__separator-slash ">/</div>|,
                            "    ",
                            "",
                            ~S|    <a href="/projects" class="pc-breadcrumb pc-breadcrumb--current" aria-current="page">|,
                            "  ",
                            ~S|      <div phx-r class="flex items-center gap-2">|,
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
                         ~S|<nav phx-r class="pc-breadcrumbs " aria-label="Breadcrumbs">|,
                         "  ",
                         "    ",
                         "",
                         ~S|    <a href="/" data-phx-link="patch" data-phx-link-state="push" class="pc-breadcrumb font-semibold text-sm">|,
                         "  ",
                         ~S|      <div phx-r class="flex items-center gap-2">|,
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
                         ~S|      <div phx-r class="pc-breadcrumbs__separator-chevron ">|,
                         ~S|  <span class="hero-chevron-right-solid pc-breadcrumbs__separator-chevron__icon" aria-hidden="true"></span>|,
                         "</div>",
                         "    ",
                         "",
                         ~S|    <a href="/projects" data-phx-link="patch" data-phx-link-state="push" class="pc-breadcrumb pc-breadcrumb--current font-semibold text-sm" aria-current="page">|,
                         "  ",
                         ~S|      <div phx-r class="flex items-center gap-2">|,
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
      html =
        render(%{
          links: [
            %{label: "Home", to: "/"},
            %{label: "Projects", to: "/projects"}
          ]
        })

      assert html == @plain_then_current
    end

    test "an icon, live_patch, the chevron separator and link_class" do
      html =
        render(%{
          separator: "chevron",
          link_class: "font-semibold text-sm",
          links: [
            %{
              label: "Home",
              icon: "hero-home",
              icon_class: "size-4",
              to: "/",
              link_type: "live_patch"
            },
            %{label: "Projects", to: "/projects", link_type: "live_patch"}
          ]
        })

      assert html == @icon_live_patch
    end

    test "a text crumb's inner wrapper is a span that carries phx-r too" do
      html = render(%{links: [%{label: "Home", to: "/"}, %{label: "Settings"}]})

      assert html =~
               ~S|<span phx-r class="pc-breadcrumb pc-breadcrumb--text pc-breadcrumb--current" aria-current="page">| <>
                 "\n      " <> ~S|<span phx-r class="flex items-center gap-2">|
    end
  end
end
