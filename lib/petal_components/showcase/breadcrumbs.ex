defmodule PetalComponents.Showcase.Breadcrumbs do
  @moduledoc false
  use PetalComponents.Showcase, component: PetalComponents.Breadcrumbs, title: "Breadcrumbs"

  example :basic, "Links from a plain list",
    description:
      "links take label and/or icon (the first crumb here is a home icon), to, and link_type (a / live_patch / live_redirect / button). The last crumb renders as the current page - strong text plus aria-current - and the nav carries an aria_label. separator=\"chevron\" swaps the slashes." do
    ~H"""
    <.breadcrumbs links={[
      %{icon: "hero-home", to: "#", link_type: "button"},
      %{label: "Projects", to: "#", link_type: "button"},
      %{label: "petal_components", to: "#", link_type: "button"}
    ]} />
    """
  end

  example :current_page, "The current page as plain text",
    description:
      "Leave to out of a crumb and it renders as plain text, not a link. Do that for the page you are on: the last crumb here has only a label, so it is a span with aria-current=\"page\" in the current-page style, and nothing on it looks clickable." do
    ~H"""
    <.breadcrumbs
      separator="chevron"
      links={[
        %{label: "Projects", to: "#", link_type: "button"},
        %{label: "petal_components", to: "#", link_type: "button"},
        %{label: "Settings"}
      ]}
    />
    """
  end
end
