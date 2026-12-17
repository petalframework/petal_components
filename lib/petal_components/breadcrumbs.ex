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
      "The crumbs, in order. Each is a map with atom keys: label and/or icon (plus icon_class), and optionally to and link_type (a / live_patch / live_redirect / button). to is optional: a crumb with no to (or to: nil) renders as plain text, not a link, so leave it out for the current page. The last crumb is marked as the current page either way."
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
          :let={wrapper}
          link={link}
          current={counter == length(@links) - 1}
          class={@link_class}
        >
          <div :if={wrapper == "div"} class="flex items-center gap-2">
            <%= if link[:icon] do %>
              <.icon name={link[:icon]} class={["pc-breadcrumb-icon", link[:icon_class]]} />
            <% end %>
            <%= if link[:label] do %>
              {link.label}
            <% end %>
          </div><span :if={wrapper == "span"} class="flex items-center gap-2">
            <%= if link[:icon] do %>
              <.icon name={link[:icon]} class={["pc-breadcrumb-icon", link[:icon_class]]} />
            <% end %>
            <%= if link[:label] do %>
              {link.label}
            <% end %>
          </span>
        </.crumb>
      <% end %>
    </nav>
    """
  end

  # A crumb with a to is a link. One with no to (the key missing or nil)
  # is plain text: a span, so it never looks or acts clickable. The slot
  # gets the tag for the inner wrapper: a div inside the link, as before,
  # and a span inside the span, because a span may not hold a div.
  # The parent writes both wrappers as literal tags, not a dynamic_tag:
  # an app that sets root_tag_attribute (Phoenix 1.8 sets phx-r) gets it
  # on a literal root tag only, and the link crumb's div had it before.
  # phx-no-format keeps the formatter from adding whitespace around the
  # slot, so a link crumb renders the same bytes as before crumbs could
  # leave out to.
  # The icon and label are therefore written twice in breadcrumbs/1, once
  # in each wrapper: change both together.
  defp crumb(assigns) do
    case crumb_kind(assigns.link) do
      :link -> link_crumb(assigns)
      :text -> text_crumb(assigns)
    end
  end

  defp link_crumb(assigns) do
    ~H"""
    <Link.a
      link_type={@link[:link_type] || "a"}
      to={@link.to}
      class={["pc-breadcrumb", @current && "pc-breadcrumb--current", @class]}
      aria-current={@current && "page"}
      phx-no-format
    >{render_slot(@inner_block, "div")}</Link.a>
    """
  end

  defp text_crumb(assigns) do
    # Built here rather than as a list in the template: HEEx joins a
    # template list's leading strings at compile time and leaves a
    # trailing space in the class when the rest of the list is empty.
    assigns =
      assign(assigns, :classes, [
        "pc-breadcrumb",
        "pc-breadcrumb--text",
        assigns.current && "pc-breadcrumb--current",
        assigns.class
      ])

    ~H"""
    <span
      class={@classes}
      aria-current={@current && "page"}
      phx-no-format
    >{render_slot(@inner_block, "span")}</span>
    """
  end

  # Only crumbs that could never render raise here. A map with a :to is a
  # link, whatever else it holds, as it always was. A map with :label or
  # :icon, or with to: nil, is text. Anything else (a string, a keyword
  # list, a map with string keys) used to fail with a KeyError, a
  # FunctionClauseError or an UndefinedFunctionError that did not say
  # which keys a crumb takes.
  defp crumb_kind(%{to: to}) when not is_nil(to), do: :link
  defp crumb_kind(%{to: nil}), do: :text

  # No :to key. A string key beside :label or :icon (%{:label => "Home",
  # "to" => "/"}) means the map was built with mixed keys, and rendering it
  # as text would drop its link without a word, so that raises too.
  defp crumb_kind(link) when is_map_key(link, :label) or is_map_key(link, :icon) do
    if Enum.all?(Map.keys(link), &is_atom/1), do: :text, else: bad_crumb(link)
  end

  defp crumb_kind(link), do: bad_crumb(link)

  defp bad_crumb(link) do
    raise ArgumentError, """
    <.breadcrumbs> cannot render the crumb #{inspect(link)}.

    Each crumb in links is a map with atom keys: :label and/or :icon, and \
    optionally :to, :link_type and :icon_class. For example \
    %{label: "Projects", to: "/projects"}, or %{label: "Settings"} for the \
    current page, which renders as plain text.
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
