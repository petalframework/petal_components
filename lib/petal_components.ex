defmodule PetalComponents do
  @moduledoc """
  Importing `use PetalComponents` brings the core component set into scope as
  unqualified function components (`<.button>`, `<.modal>`, `<.table>`, …).

  The `PetalComponents.Chat` family (`conversation`, `chat_message`, `markdown`,
  `tool_call`, …) is intentionally **not** part of this import. It defines
  generically-named functions like `markdown/1` that would clash with an app's
  own helpers, so you opt into it explicitly and call it namespaced:

      alias PetalComponents.Chat

      <Chat.conversation id="chat">
        <Chat.chat_message role="assistant"><Chat.markdown content={@text} /></Chat.chat_message>
      </Chat.conversation>

  See the [streaming chat guide](streaming_chat.html) for the full setup.
  """
  defmacro __using__(_) do
    quote do
      unquote(import_block())

      alias PetalComponents.HeroiconsV1
    end
  end

  @doc false
  # The modules `use PetalComponents` imports, read from the import itself.
  # `mix petal.check` uses this list to know which local calls (`<.button>`)
  # are petal components, so the import and the check cannot drift apart.
  def imported_modules do
    {:import, _, [{{:., _, [{:__aliases__, _, base}, :{}]}, _, aliases}]} = import_block()

    for {:__aliases__, _, parts} <- aliases, do: Module.concat(base ++ parts)
  end

  # What `use PetalComponents` imports. Keep it one import of bare module
  # names inside one pair of braces, and keep that text out of the comments
  # above it: tools read this file as text to learn the list. Petal Pro 4.4
  # to 4.5 ship a test that does, and it fails in a customer's app when the
  # block changes shape. test/petal/use_petal_components_test.exs pins it.
  defp import_block do
    quote do
      import PetalComponents.{
        Accordion,
        Alert,
        AlertDialog,
        Avatar,
        Badge,
        Aurora,
        BorderBeam,
        BorderPlasma,
        BrandIcon,
        Breadcrumbs,
        Button,
        ButtonGroup,
        Calendar,
        Card,
        Carousel,
        Chart,
        Collapsible,
        ColorSchemeSwitch,
        Confetti,
        Container,
        ContextMenu,
        Dropdown,
        Empty,
        Field,
        FileUpload,
        Filters,
        Form,
        HoverCard,
        Icon,
        Input,
        Kbd,
        ComboBox,
        DataTable,
        DatePicker,
        Command,
        InputGroup,
        InputOtp,
        LanguageSelect,
        Link,
        Loading,
        LocalTime,
        Marquee,
        Meteors,
        Modal,
        NavigationMenu,
        NumberField,
        NumberTicker,
        Pagination,
        Popover,
        Progress,
        QrCode,
        Rating,
        Resizable,
        ScrollArea,
        Scrollspy,
        Separator,
        Skeleton,
        Slider,
        SlideOver,
        SocialButton,
        Sortable,
        Sparkline,
        ShineBorder,
        Sidebar,
        SpotlightCard,
        Stepper,
        Table,
        Timeline,
        Toast,
        Tabs,
        Tree,
        ToggleGroup,
        Tooltip,
        TextAnimation,
        Typography,
        UserDropdownMenu,
        Menu
      }
    end
  end

  # Deprecated: components no longer use Alpine.js — they're LiveView.JS only.
  # Kept for backwards-compatibility; always returns "live_view_js".
  @default_js_lib Application.compile_env(:petal_components, :default_js_lib, "live_view_js")
  def default_js_lib() do
    @default_js_lib
  end
end
