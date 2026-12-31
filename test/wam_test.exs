defmodule WAMTest do
  use ExUnit.Case

  doctest WAM

  @base 10000

  describe "correctness" do
    test "weights" do
      weights = %{1 => 10, 2 => 4, 3 => 5}
      wam = WAM.new(weights)
      values =
        Enum.reduce(1..(19 * @base), %{}, fn _, acc ->
          n = WAM.get(wam, :rand.uniform(3) - 1, :rand.uniform())
          Map.update(acc, n, 0, &(&1 + 1))
        end)

      Enum.each(values, fn {value, count} ->
        weight = Map.get(weights, value)
        assert_in_delta(count / @base, weight, 1)
      end)
    end

    test "probabilities" do
      weights = %{1 => 10, 2 => 4, 3 => 5}
      probabilities = Map.new(weights, fn {v, w} -> {v, w/19} end)
      wam = WAM.new(probabilities)
      values =
        Enum.reduce(1..(19 * @base), %{}, fn _, acc ->
          n = WAM.get(wam, :rand.uniform(3) - 1, :rand.uniform())
          Map.update(acc, n, 0, &(&1 + 1))
        end)

      Enum.each(values, fn {value, count} ->
        weight = Map.get(weights, value)
        assert_in_delta(count / @base, weight, 1)
      end)
    end
  end

  describe "zero weights" do
    test "extreme scales preserve equal shares and mute the zero-weight slot" do
      for weight <- [5.0e-324, 1.0e-323, 1.0e308, 1.7976931348623157e308],
          table <- [WAM.new(a: weight, b: weight, off: 0), WAM.new([:a, :b, :off], [weight, weight, 0])] do
        assert shares(table) == %{a: 0.5, b: 0.5, off: 0.0}

        for index <- 0..(table.size - 1), sample <- [0.0, 1 - :math.pow(2, -53)] do
          assert WAM.get(table, index, sample) in [:a, :b]
        end
      end
    end

    test "a single positive subnormal weight fills every bucket" do
      table = WAM.new(active: 5.0e-324, off: 0)
      assert shares(table) == %{active: 1.0, off: 0.0}
    end

    test "rescaling preserves unequal shares with several muted slots" do
      for weight <- [5.0e-324, 4.0e307] do
        table = WAM.new(a: weight, off: 0, b: 3 * weight, muted: 0.0)
        assert shares(table) == %{a: 0.25, off: 0.0, b: 0.75, muted: 0.0}
      end
    end

    test "a muted value is never drawn, whatever rng is handed in" do
      wam = WAM.new([{:a, 10}, {:muted, 0}, {:c, 5}])

      for index <- 0..2, rng <- [0.0, 0.25, 0.5, 0.75, 1.0, 1.1, 2.0] do
        assert WAM.get(wam, index, rng) != :muted
      end
    end

    test "several muted values are all unreachable at once" do
      wam = WAM.new([{:a, 0}, {:b, 7}, {:c, 0}, {:d, 3}, {:e, 0}])

      for index <- 0..4, rng <- [0.0, 0.25, 0.5, 0.75, 1.0, 1.1] do
        assert WAM.get(wam, index, rng) in [:b, :d]
      end
    end

    test "a muted value carries a probability of exactly 0.0" do
      wam = WAM.new([{:a, 10}, {:muted, 0}, {:c, 5}])

      assert elem(wam.probs, 1) === 0.0
    end
  end

  defp shares(table) do
    0..(table.size - 1)
    |> Enum.reduce(%{}, fn index, totals ->
      kept = elem(table.probs, index)
      value = WAM.at(table, index)
      other = WAM.at(table, elem(table.aliases, index))

      totals
      |> Map.update(value, kept, &(&1 + kept))
      |> Map.update(other, 1 - kept, &(&1 + (1 - kept)))
    end)
    |> Map.new(fn {value, total} -> {value, total / table.size} end)
  end

  describe "an index outside the table" do
    test "is refused by the drawing functions, in both directions" do
      wam = WAM.new([{:a, 10}, {:b, 4}])

      for index <- [2, 5, -1, -10] do
        assert WAM.index(wam, index, 0.5) == {:error, :invalid_index}
        assert WAM.fetch(wam, index, 0.5) == {:error, :invalid_index}
        assert WAM.get(wam, index, 0.5) == nil
        assert WAM.get(wam, index, 0.5, :none) == :none
      end
    end

    test "is refused by the reading functions, in both directions" do
      wam = WAM.new([{:a, 10}, {:b, 4}])

      for index <- [2, 5, -1, -10] do
        assert WAM.fetch_at(wam, index) == {:error, :invalid_index}
        assert WAM.at(wam, index) == nil
        assert WAM.at(wam, index, :none) == :none
      end
    end
  end

  describe "weights that sum to zero" do
    test "integer zeros are refused" do
      assert_raise(ArgumentError, fn -> WAM.new([{:a, 0}, {:b, 0}]) end)
    end

    test "float zeros are refused the same way integer zeros are" do
      assert_raise(ArgumentError, fn -> WAM.new([{:a, 0.0}, {:b, 0.0}]) end)
    end

    test "a single value weighted zero is refused" do
      assert_raise(ArgumentError, fn -> WAM.new([{:only, 0}]) end)
    end

    test "the message says nothing is drawable" do
      message = assert_raise(ArgumentError, fn -> WAM.new(%{a: 0, b: 0}) end).message

      assert message =~ "sum to 0"
      assert message =~ "nothing is drawable"
    end
  end

  describe "&at/3 and &fetch_at/2" do
    test "read the value at an index without drawing" do
      wam = WAM.new([{:a, 10}, {:b, 4}, {:c, 5}])

      assert WAM.at(wam, 0) == :a
      assert WAM.at(wam, 1) == :b
      assert WAM.at(wam, 2) == :c
      assert WAM.fetch_at(wam, 0) == {:ok, :a}
    end

    test "fall back for an index out of range" do
      wam = WAM.new([{:a, 10}, {:b, 4}])

      assert WAM.at(wam, 2) == nil
      assert WAM.at(wam, 2, :none) == :none
      assert WAM.at(wam, -1, :none) == :none
      assert WAM.fetch_at(wam, 5) == {:error, :invalid_index}
      assert WAM.fetch_at(wam, -1) == {:error, :invalid_index}
    end
  end

  describe "&new/1" do
    test "map with weights" do
      wam = WAM.new(%{1 => 10, 2 => 4, 3 => 5})
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.6315789473684211, 0.7894736842105263},
          size: 3
        } == wam
      )
    end

    test "map with probabilities" do
      wam = WAM.new(%{1 => 10/19, 2 => 4/19, 3 => 5/19})
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.631578947368421, 0.7894736842105263},
          size: 3
        } == wam
      )
    end

    test "list with weights" do
      wam = WAM.new([{1, 10}, {2, 4}, {3, 5}])
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.6315789473684211, 0.7894736842105263},
          size: 3
        } == wam
      )
    end

    test "list with probabilities" do
      wam = WAM.new([{1, 10/19}, {2, 4/19}, {3, 5/19}])
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.631578947368421, 0.7894736842105263},
          size: 3
        } == wam
      )
    end
  end

  describe "&new/2" do
    test "weights" do
      wam = WAM.new([1, 2, 3], [10, 4, 5])
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.6315789473684211, 0.7894736842105263},
          size: 3
        } == wam
      )
    end

    test "probabilities" do
      wam = WAM.new([1, 2, 3], [10/19, 4/19, 5/19])
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {1.0, 0.631578947368421, 0.7894736842105263},
          size: 3
        } == wam
      )
    end

    test "different lengths" do
      assert_raise(FunctionClauseError, fn -> WAM.new([1, 2, 3, 4], [10, 4, 5]) end)
      assert_raise(FunctionClauseError, fn -> WAM.new([1, 2, 3], [10, 4, 5, 2]) end)
    end
  end
end
