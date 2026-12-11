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
      # Hybrid post-quantum key exchange only; host and user keys stay classical
      # (OpenSSH has no PQ signatures).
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
      {
        path = "${persist}/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
  };
}
