defmodule PetalComponents.Check.HeexTest do
  use PetalComponents.CheckCase, async: true

  alias PetalComponents.Check.Heex
  alias PetalComponents.Check.Rules.ComboboxVariant
  alias PetalComponents.Check.Rules.LiteralNeutral

  defmodule OddTokenizer do
    # Same API as LiveView's tokenizer, but returns a token shape nobody knows.
    def init(_, _, _, _), do: nil
    def tokenize(_text, _meta, acc, cont, _state), do: {acc, cont}
    def finalize(_acc, _file, _cont, _src), do: [{:weird, "x"}]
  end

  # LiveView's tokenizer has had two shapes: finalize/4 (1.1, and 1.2 up to
  # 1.2.16) and finalize/5 (1.2.17 on, which also takes a trim function).
  # These stand-ins each export one shape and pass the work on to the
  # installed tokenizer, so both shapes are read on whichever LiveView the
  # suite runs with.
  defmodule Installed do
    def mod,
      do:
        Enum.find(
          [Phoenix.LiveView.TagEngine.Tokenizer, Phoenix.LiveView.Tokenizer],
          &Code.ensure_loaded?/1
        )

    def finalize(tokens, file, cont, source, trim) do
      mod = mod()

      if function_exported?(mod, :finalize, 5),
        do: mod.finalize(tokens, file, cont, source, trim),
        else: mod.finalize(tokens, file, cont, source)
    end
  end

  defmodule FinalizeFour do
    def init(indent, file, source, handler),
      do: Installed.mod().init(indent, file, source, handler)

    def tokenize(text, meta, tokens, cont, state),
      do: Installed.mod().tokenize(text, meta, tokens, cont, state)

    def finalize(tokens, file, cont, source),
      do: Installed.finalize(tokens, file, cont, source, &String.trim_leading/1)
  end

  defmodule FinalizeFive do
    def init(indent, file, source, handler),
      do: Installed.mod().init(indent, file, source, handler)

    def tokenize(text, meta, tokens, cont, state),
      do: Installed.mod().tokenize(text, meta, tokens, cont, state)

    def finalize(tokens, file, cont, source, trim) when is_function(trim, 1),
      do: Installed.finalize(tokens, file, cont, source, trim)
  end

  defmodule NoFinalize do
    def init(indent, file, source, handler),
      do: Installed.mod().init(indent, file, source, handler)

    def tokenize(text, meta, tokens, cont, state),
      do: Installed.mod().tokenize(text, meta, tokens, cont, state)
  end

  # One template with most of what the reader handles: a component, a slot,
  # string attrs in both quotes and with spaces round `=`, expression attrs
  # and bodies, void tags, an EEx block, an HTML comment and a script.
  @shapes_src """
  <div class="bg-zinc-100 p-4">
    <.dropdown label='Menu' placement = "left">
      <:item class={["bg-slate-50", @x]}>x</:item>
    </.dropdown>
    <br><input type="text">
    <%= if @a do %>
      <p class="text-zinc-700">{@t <> " text-gray-500"}</p>
    <% end %>
    <!-- note -->
    <script>if (a < b) { x() }</script>
  </div>
  """

  defp tag_digest(src, tok) do
    {:ok, frag} = Heex.fragment(src, & &1, tok)

    for t <- frag.tags do
      {t.kind, t.name, t.line, t.column,
       Enum.map(t.attrs, &{&1.name, &1.value, &1.line, &1.column})}
    end
  end

  defp finding_digest(r), do: r.findings |> Enum.map(&{&1.rule, &1.line, &1.column, &1.subject})

  describe "every known tokenizer shape reads HEEx the same way" do
    test "the installed LiveView's tokenizer is read (1.2.17 broke the finalize/4 call)" do
      assert {:ok, mod} = Heex.tokenizer()

      assert tag_digest(@shapes_src, mod) == [
               {:tag, "div", 1, 1, [{"class", {:string, "bg-zinc-100 p-4"}, 1, 6}]},
               {:local_component, "dropdown", 2, 3,
                [{"label", {:string, "Menu"}, 2, 14}, {"placement", {:string, "left"}, 2, 27}]},
               {:slot, "item", 3, 5, [{"class", {:expr, ~s(["bg-slate-50", @x])}, 3, 12}]},
               {:tag, "br", 5, 3, []},
               {:tag, "input", 5, 7, [{"type", {:string, "text"}, 5, 14}]},
               {:tag, "p", 7, 5, [{"class", {:string, "text-zinc-700"}, 7, 8}]},
               {:tag, "script", 10, 3, []}
             ]
    end

    test "the shape is found by what the module exports, not by version" do
      assert Heex.tokenizer([FinalizeFour]) == {:ok, FinalizeFour}
      assert Heex.tokenizer([FinalizeFive]) == {:ok, FinalizeFive}

      assert Heex.tokenizer([NoFinalize]) ==
               {:error, "#{inspect(NoFinalize)} no longer has the functions this check calls"}
    end

    test "finalize/4 and finalize/5 give the same tags and the same findings" do
      four = tag_digest(@shapes_src, FinalizeFour)
      assert four == tag_digest(@shapes_src, FinalizeFive)
      assert length(four) == 7

      files = %{"lib/a.html.heex" => @shapes_src}
      by_four = run_files(files, tokenizer: {:ok, FinalizeFour})
      by_five = run_files(files, tokenizer: {:ok, FinalizeFive})
      by_installed = run_files(files)

      assert by_four.unchecked == []
      assert finding_digest(by_four) == finding_digest(by_five)
      assert finding_digest(by_four) == finding_digest(by_installed)

      assert finding_digest(by_four) == [
               {"literal-neutral", 1, 13, "bg-zinc-100"},
               {"literal-neutral", 3, 21, "bg-slate-50"},
               {"literal-neutral", 7, 15, "text-zinc-700"}
             ]
    end

    test "an unclosed HTML comment is unchecked at the same place in each shape" do
      files = %{"lib/a.html.heex" => "<p>x</p>\n  <!-- open\n"}

      for tok <- [FinalizeFour, FinalizeFive] do
        r = run_files(files, tokenizer: {:ok, tok})
        assert [%{kind: :parse, line: 2, column: 3, reason: reason}] = r.unchecked
        assert reason =~ "expected closing `-->` for comment"
      end
    end
  end

  test "picks the tokenizer module that matches the installed LiveView" do
    {:ok, mod} = Heex.tokenizer()

    [major, minor | _] =
      Heex.live_view_version() |> String.split(".") |> Enum.map(&String.to_integer/1)

    if {major, minor} >= {1, 2},
      do: assert(mod == Phoenix.LiveView.TagEngine.Tokenizer),
      else: assert(mod == Phoenix.LiveView.Tokenizer)
  end

  test "the live view version is known (the app spec is loaded first)" do
    assert Heex.live_view_version() =~ ~r/^\d+\.\d+\.\d+/
  end

  test "a tokenizer that returns unknown token shapes makes the fragment unchecked" do
    r =
      run_files(%{"lib/a.html.heex" => "<p>x</p>\n"},
        tokenizer: {:ok, OddTokenizer},
        rules: [LiteralNeutral]
      )

    assert [%{kind: :parse, reason: reason}] = r.unchecked
    assert reason =~ "token shape this check does not know"
  end

  test "a failed guard: every HEEx file is unchecked as [tokenizer], strict exits 4" do
    files = %{
      "lib/a.html.heex" => "<p>x</p>\n",
      "lib/b.ex" => in_module("<p>y</p>"),
      "lib/c.ex" => "defmodule C do\n  def x, do: 1\nend\n"
    }

    r =
      run_files(files,
        tokenizer: {:error, "the canary did not match"},
        strict: true,
        rules: [ComboboxVariant]
      )

    assert r.tokenizer_error == "the canary did not match"
    assert r.unchecked |> Enum.map(& &1.path) |> Enum.sort() == ["lib/a.html.heex", "lib/b.ex"]
    assert Enum.all?(r.unchecked, &(&1.kind == :tokenizer))
    assert r.exit_status == 4

    text = Enum.join(PetalComponents.Check.Format.text(r), "\n")

    assert text =~
             "unchecked [tokenizer] HEEx in 2 files not checked: the canary did not match. fix: this petal_components cannot read HEEx with phoenix_live_view "

    assert text =~
             "if mix hex.outdated petal_components shows a newer petal_components, run mix deps.update petal_components, " <>
               "otherwise pin phoenix_live_view to the last version that worked and report it at " <>
               "https://github.com/petalframework/petal_components/issues"

    # The old advice named the minor ("below 1.2"), which would have sent a
    # 1.2 app back to 1.1 for a break that one patch release caused.
    refute text =~ "pin phoenix_live_view below"

    assert text =~
             "petal.check --strict failed: HEEx could not be read with this phoenix_live_view"

    refute text =~ "lib/a.html.heex:1:1: unchecked"
  end

  test "string units in Elixir and CSS still run when the guard fails" do
    t = Enum.join(["bg", "zinc", "100"], "-")
    files = %{"lib/c.ex" => "defmodule C do\n  def x, do: \"#{t}\"\nend\n"}
    r = run_files(files, tokenizer: {:error, "nope"}, strict: true, rules: [LiteralNeutral])
    assert [%{rule: "literal-neutral"}] = r.findings
    assert r.exit_status == 1
  end

  test "an unterminated attr quote in one fragment leaves the others checked" do
    src = """
    defmodule A do
      use PetalComponents
      def a(assigns), do: ~H|<div class="oops>x</div>|
      def b(assigns), do: ~H|<.field type="combobox" variant="input" />|
    end
    """

    r = run_files(%{"lib/a.ex" => src}, rules: [ComboboxVariant])
    assert [%{kind: :parse, line: 3}] = r.unchecked
    assert [%{rule: "combobox-variant", line: 4}] = r.findings
  end

  test "an EEx error is unchecked at its position" do
    r = run_files(%{"lib/a.html.heex" => "<p>\n<%= if @a\n</p>\n"}, rules: [ComboboxVariant])
    assert [%{kind: :parse, line: 2}] = r.unchecked
  end

  describe "tags that do not balance are unchecked, as the HEEx engine rejects them" do
    test "a closing tag that does not match, and strict exits 2" do
      r =
        run_files(%{"lib/a.html.heex" => "<div class=\"p-4\">\n  <span>hi</div>\n</span>\n"},
          rules: [ComboboxVariant],
          strict: true
        )

      assert [%{kind: :parse, line: 2, column: 11, reason: reason}] = r.unchecked

      assert reason ==
               "this HEEx could not be read: unmatched closing tag </div>, expected </span>"

      assert r.exit_status == 2
    end

    test "an open tag never closed, in a ~H fragment" do
      src = in_module("<div class=\"p-4\"\n  <p>broken")
      r = run_files(%{"lib/a.ex" => src}, rules: [ComboboxVariant])
      assert [%{kind: :parse, reason: reason}] = r.unchecked
      assert reason =~ "the template ends without a closing tag for <div"
    end

    test "a stray closing tag and a component left open" do
      r = run_files(%{"lib/a.html.heex" => "<p>x</p>\n</div>\n"}, rules: [ComboboxVariant])

      assert [
               %{
                 line: 2,
                 reason: "this HEEx could not be read: closing tag </div> has no opening tag"
               }
             ] =
               r.unchecked

      r = run_files(%{"lib/a.html.heex" => "<.card>\n  <p>x</p>\n"}, rules: [ComboboxVariant])
      assert [%{line: 1, reason: reason}] = r.unchecked
      assert reason =~ "<.card>"
    end

    test "valid templates stay checked: void, self-closing, slots, remote calls, EEx blocks, script" do
      src = """
      <div>
        <br><input type="text"><img src="x"/>
        <.card><:header>Hi</:header></.card>
        <.icon name="hero-x-mark" />
        <AppWeb.Layouts.app flash={@flash}><p>x</p></AppWeb.Layouts.app>
        <%= if @a do %>
          <p>a</p>
        <% else %>
          <span>b</span>
        <% end %>
        <script>if (a < b) { x() }</script>
        <!-- <div> -->
      </div>
      """

      assert run_files(%{"lib/a.html.heex" => src}, rules: [ComboboxVariant]).unchecked == []
    end
  end
end
