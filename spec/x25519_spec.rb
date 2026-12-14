# frozen_string_literal: true

RSpec.describe X25519 do
  it "has a version number" do
    expect(described_class::VERSION).not_to be_nil
  end

  describe ".diffie_hellman" do
    let(:example_scalar) { unhex(X25519::TestVectors::VARIABLE_BASE.first.scalar) }

    it "raises ArgumentError if one of the inputs is the wrong length" do
      expect { described_class.diffie_hellman("foo", "bar") }.to raise_error(ArgumentError)
    end

    it "raises TypeError if one of the inputs is nil" do
      expect { described_class.diffie_hellman(nil, "foobar") }.to raise_error(TypeError)
    end

    it "raises InvalidKeyError if the point is degenerate" do
      degenerate_key = "\0" * X25519::KEY_SIZE

      expect do
        described_class.diffie_hellman(example_scalar, degenerate_key)
      end.to raise_error(X25519::InvalidKeyError)
    end

    # Low-order points and non-canonical encodings of them (u = 0, 1, p - 1, p, p + 1, order-8 points)
    %w[
      0000000000000000000000000000000000000000000000000000000000000080
      0100000000000000000000000000000000000000000000000000000000000000
      0100000000000000000000000000000000000000000000000000000000000080
      ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f
      edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f
      eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f
      e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800
      e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b880
      5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f1157
    ].each do |hex_key|
      it "raises InvalidKeyError for the low-order point #{hex_key}" do
        expect do
          described_class.diffie_hellman(example_scalar, unhex(hex_key))
        end.to raise_error(X25519::InvalidKeyError)
      end
    end

    it "raises InvalidKeyError for an all-zero key in a non-binary encoding" do
      degenerate_key = ("\0" * X25519::KEY_SIZE).force_encoding(Encoding::UTF_16LE)

      expect do
        described_class.diffie_hellman(example_scalar, degenerate_key)
      end.to raise_error(X25519::InvalidKeyError)
    end

    context "with RFC 7748 test vectors" do
      it "passes the test vectors" do
        X25519::TestVectors::VARIABLE_BASE.each do |v|
          shared_secret = described_class.diffie_hellman(unhex(v.scalar), unhex(v.input_coord))
          expect(hex(shared_secret)).to eq v.output_coord
        end
      end
    end
  end
end
