{
  persist,
  username,
  ...
}:
{
  # services.openssh.openFirewall defaults to true and already opens
  # services.openssh.ports, so no networking.firewall entry is needed here.
  services.openssh = {
    enable = true;
    ports = [ 50642 ];
    allowSFTP = false;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      AllowUsers = [ username ];
      # Hybrid post-quantum key exchange only.
      # Signatures: ML-DSA-44+Ed25519 hybrid. The Ed25519 host key stays on disk
      # (agenix's age identity) but is no longer offered. Ed25519 user keys stay
      # accepted until every client has a hybrid one; then drop it below.
      # Plain strings: only KexAlgorithms, Ciphers and Macs take lists in the
      # module.
      HostKeyAlgorithms = "ssh-mldsa44-ed25519";
      PubkeyAcceptedAlgorithms = "ssh-mldsa44-ed25519,ssh-ed25519";
      KexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
        "sntrup761x25519-sha512@openssh.com"
      ];
      # Symmetric crypto needs no hybrid: 256-bit keys keep ~128-bit security
      # against Grover. AEAD only, no CTR+MAC.
      Ciphers = [
        "chacha20-poly1305@openssh.com"
        "aes256-gcm@openssh.com"
      ];
    };
    hostKeys = [
      # Kept regardless of the algorithm lists: it is also agenix's age identity.
      {
        path = "${persist}/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
      {
        path = "${persist}/etc/ssh/ssh_host_mldsa44_ed25519_key";
        type = "mldsa44-ed25519";
      }
    ];
  };
}
