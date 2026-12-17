defmodule PetalComponents.Breadcrumbs do
  use Phoenix.Component
  import PetalComponents.Icon
  alias PetalComponents.Link

  attr(:separator, :string, default: "slash", values: ["slash", "chevron"])
  attr(:class, :any, default: nil, doc: "Parent div CSS class")
  attr(:separator_class, :any, default: nil, doc: "Separator div CSS class")
  attr(:link_class, :any, default: nil, doc: "Link class CSS")

  attr(:links, :list,
    default: [],
    doc:
      "The crumbs, in order. Each is a map with label and/or icon (plus icon_class), and optionally to and link_type (a / live_patch / live_redirect / button). to is optional: a crumb with no to (or to: nil) renders as plain text, not a link, so leave it out for the current page. The last crumb is marked as the current page either way."
  )

  attr(:aria_label, :string, default: "Breadcrumbs", doc: "ARIA label for the nav")
  attr(:rest, :global)

  # Example:
  # <.breadcrumbs separator="chevron"
  #   class="mt-3"
  #   link_class="text-blue-500 text-sm font-semibold"
  #   links={[
  #     %{ to: "/", icon: "hero-home", icon_class: "text-blue-500" },
  #     %{ label: "Projects", to: "/projects", link_type: "a|live_patch|live_redirect|button" },
  #     %{ label: "Settings" }
  #   ]}
  # />
  #
  # The last crumb has no to: it is the current page, so it renders as
  # plain text (a span with aria-current="page"), not a link. Any crumb
  # with no to, or with to: nil, renders that way, and its link_type is
  # ignored.
  def breadcrumbs(assigns) do
    ~H"""
    <nav {@rest} class={["pc-breadcrumbs", @class]} aria-label={@aria_label}>
      <%= for {link, counter} <- Enum.with_index(@links) do %>
        <%= if counter > 0 do %>
          <.separator type={@separator} class={@separator_class} />
        <% end %>

        <.crumb
          link={link}
          current={counter == length(@links) - 1}
          class={@link_class}
        >
          <div class="flex items-center gap-2">
            <%= if link[:icon] do %>
              <.icon name={link[:icon]} class={["pc-breadcrumb-icon", link[:icon_class]]} />
            <% end %>
            <%= if link[:label] do %>
              {link.label}
            <% end %>
          </div>
        </.crumb>
      <% end %>
    </nav>
    """
  end

  # A crumb with a to is a link. One with no to (the key missing or nil)
  # is plain text: a span, so it never looks or acts clickable.
  # phx-no-format keeps the formatter from adding whitespace around the
  # slot, so a link crumb renders the same bytes as before crumbs could
  # leave out to.
  defp crumb(%{link: %{to: to}} = assigns) when not is_nil(to) do
    ~H"""
    <Link.a
      link_type={@link[:link_type] || "a"}
      to={@link.to}
      class={["pc-breadcrumb", @current && "pc-breadcrumb--current", @class]}
      aria-current={@current && "page"}
      phx-no-format
    >{render_slot(@inner_block)}</Link.a>
    """
  end

  defp crumb(assigns) do
    ~H"""
    <span
      class={[
        "pc-breadcrumb",
        "pc-breadcrumb--text",
        @current && "pc-breadcrumb--current",
        @class
      ]}
      aria-current={@current && "page"}
      phx-no-format
    >{render_slot(@inner_block)}</span>
    """
  end

  defp separator(%{type: "slash"} = assigns) do
    ~H"""
    <div aria-hidden="true" class={["pc-breadcrumbs__separator-slash", @class]}>/</div>
    """
  end

  defp separator(%{type: "chevron"} = assigns) do
    ~H"""
    <div class={["pc-breadcrumbs__separator-chevron", @class]}>
      <.icon
        name="hero-chevron-right-solid"
        aria-hidden="true"
        class="pc-breadcrumbs__separator-chevron__icon"
      />
    </div>
    """
  end
end
