defmodule WAMTest do
  use ExUnit.Case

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

  describe "&new/1" do
    test "map with weights" do
      wam = WAM.new(%{1 => 10, 2 => 4, 3 => 5})
      assert(
        %WAM{
          aliases: {0, 0, 0},
          values: {1, 2, 3},
          probs: {0.0, 0.3684210526315789, 0.21052631578947364},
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
          probs: {1.0, 0.3684210526315789, 0.21052631578947367},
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
          probs: {0.0, 0.3684210526315789, 0.21052631578947364},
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
          probs: {1.0, 0.3684210526315789, 0.21052631578947367},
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
          probs: {0.0, 0.3684210526315789, 0.21052631578947364},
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
          probs: {1.0, 0.3684210526315789, 0.21052631578947367},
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
