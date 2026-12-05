-- Contract tests for ReplicatedStorage.Shared.core.NumberFormat.
return function(t)
	local core = game:GetService("ReplicatedStorage").Shared.core
	local BigNum = require(core.BigNum)
	local NumberFormat = require(core.NumberFormat)
	local expect = t.expect

	local function expectText(value, text)
		local actual = NumberFormat.short(value)
		if actual ~= text then
			error(string.format("%s: expected %q, got %q", BigNum.serialize(value), text, actual), 2)
		end
	end

	local function expectNumbers(cases)
		for _, case in cases do
			expectText(BigNum.fromNumber(case[1]), case[2])
		end
	end

	t.test("shows values below one thousand without a suffix", function()
		expectNumbers({
			{ 0, "0" },
			{ 1, "1" },
			{ 10, "10" },
			{ 100, "100" },
			{ 109, "109" },
			{ 999, "999" },
			{ 2.5, "2.5" },
			{ 1.05, "1.05" },
			{ 12.34, "12.3" },
			{ 999.9, "999" },
		})
	end)

	t.test("shows values below one with at most two decimals", function()
		expectNumbers({
			{ 0.5, "0.5" },
			{ 0.25, "0.25" },
			{ 0.129, "0.12" },
			{ 0.05, "0.05" },
			{ 0.019, "0.01" },
			{ 0.009, "0" },
		})
	end)

	t.test("matches the format used in the specification", function()
		expectNumbers({
			{ 1e6, "1M" },
			{ 2.4e6, "2.4M" },
			{ 1e16, "10Qa" },
		})
	end)

	t.test("keeps three significant digits with suffixes", function()
		expectNumbers({
			{ 1000, "1K" },
			{ 1005, "1K" },
			{ 1010, "1.01K" },
			{ 1500, "1.5K" },
			{ 24500, "24.5K" },
			{ 245000, "245K" },
			{ 100000, "100K" },
		})
	end)

	t.test("never rounds up across a boundary", function()
		expectNumbers({
			{ 999999, "999K" },
			{ 999999999, "999M" },
			{ 1999999, "1.99M" },
			{ 999999999999999, "999T" },
			{ 9.999, "9.99" },
		})
	end)

	t.test("uses each suffix in order", function()
		local suffixes = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
		for index, suffix in suffixes do
			expectText(BigNum.new(1, index * 3), "1" .. suffix)
			expectText(BigNum.new(5, index * 3 + 2), "500" .. suffix)
		end
	end)

	t.test("switches to scientific notation after the last suffix", function()
		expectText(BigNum.new(9.99999, 35), "999Dc")
		expectText(BigNum.new(1, 36), "1e36")
		expectText(BigNum.new(1.239, 36), "1.23e36")
		expectText(BigNum.new(4.5, 1000000), "4.5e1000000")
		expectText(BigNum.new(1, BigNum.MAX_EXPONENT), "1e9007199254740991")
	end)

	t.test("truncates every integer up to 200000 correctly", function()
		for value = 1, 200000 do
			if value % 10_000 == 0 then
				task.wait() -- let Studio breathe: long loops without a yield can drop the MCP connection
			end
			local expected
			if value < 1000 then
				expected = tostring(value)
			else
				-- Reference built from the decimal text of the integer itself.
				local text = tostring(value)
				local whole = #text - 3
				local fraction = string.gsub(string.sub(text, whole + 1, 3), "0+$", "")
				expected = string.sub(text, 1, whole) .. (if fraction == "" then "" else "." .. fraction) .. "K"
			end
			expectText(BigNum.fromNumber(value), expected)
		end
	end)
end
