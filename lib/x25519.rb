# frozen_string_literal: true

require "securerandom"

require "x25519/version"

require "x25519/montgomery_u"
require "x25519/scalar"
require "x25519/test_vectors"

# Native extension backends
require "x25519_ref10"
begin
  require "x25519_precomputed"
rescue LoadError
  require "x25519/precomputed_not_available"
end

# The X25519 elliptic curve Diffie-Hellman algorithm
module X25519
  module_function

  # Size of an X25519 key (public or private) in bytes
  KEY_SIZE = 32

  # Raised when we detect a degenerate (i.e. low-order) public key
  InvalidKeyError = Class.new(StandardError)

  # Raised when the built-in self-test fails
  SelfTestFailure = Class.new(StandardError)

  class << self
    # Obtain the backend provider module
    attr_accessor :provider
  end

  # ref10 is the default provider
  self.provider = X25519::Provider::Ref10

  # X25519::Precomputed requires a 4th generation Intel Core CPU or newer,
  # so only enable it if we detect we're on a supported platform. Otherwise,
  # fall back to the ref10 portable C implementation.
  self.provider = X25519::Provider::Precomputed if X25519::Provider::Precomputed.available?

  # Raw fixed-base scalar multiplication function that acts directly on
  # bytestrings. Calculates the coordinate of the elliptic curve point that
  # represents the public key for a given scalar.
  #
  # @param scalar_bytes [String] a serialized private scalar
  #
  # @return [String] compressed Montgomery-u coordinate of the resulting point
  def calculate_public_key(scalar_bytes)
    validate_key_bytes(scalar_bytes)
    provider.scalarmult_base(scalar_bytes)
  end

  # Raw Diffie-Hellman function that acts directly on bytestrings. An
  # alternative to the object-oriented API
  #
  # @param scalar_bytes [String] a serialized private scalar
  # @param montgomery_u_bytes [String] a point we wish to multiply by the scalar
  #
  # @return [String] resulting point, serialized as bytes
  def diffie_hellman(scalar_bytes, montgomery_u_bytes)
    validate_key_bytes(scalar_bytes)
    validate_key_bytes(montgomery_u_bytes)

    shared_secret = provider.scalarmult(scalar_bytes, montgomery_u_bytes)

    # Low-order points (u = 0, 1, p - 1, the order-8 points, and their non-canonical
    # encodings) yield an all-zero shared secret regardless of the scalar (RFC 7748 6.1).
    # OR every byte together instead of using String#== so the check has no early exit.
    raise InvalidKeyError, "degenerate public key" if shared_secret.each_byte.reduce(0, :|).zero?

    shared_secret
  end

  # Ensure a serialized key meets the requirements
  def validate_key_bytes(key_bytes)
    raise TypeError, "expected String, got #{key_bytes.class}" unless key_bytes.is_a?(String)
    return true if key_bytes.bytesize == KEY_SIZE

    raise ArgumentError, "expected #{KEY_SIZE}-byte String, got #{key_bytes.bytesize}"
  end

  # Perform a self-test to ensure the selected provider is working
  def self_test
    X25519::TestVectors::VARIABLE_BASE.each do |v|
      shared_secret = provider.scalarmult([v.scalar].pack("H*"), [v.input_coord].pack("H*"))
      raise SelfTestFailure, "self test failed!" unless shared_secret.unpack1("H*") == v.output_coord
    end

    X25519::TestVectors::FIXED_BASE.each do |v|
      public_key = provider.scalarmult_base([v.scalar].pack("H*"))
      raise SelfTestFailure, "self test failed!" unless public_key.unpack1("H*") == v.output_coord
    end

    true
  end
end

# Automatically run self-test when library loads
X25519.self_test
