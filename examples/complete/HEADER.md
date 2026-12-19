<div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete flow log example

A subnet log takes priority over the VNet log for the workloads subnet. It sends traffic analytics to Log Analytics every ten minutes. Check the NTANetAnalytics table after generating traffic.

The example looks up NetworkWatcher_&lt;region&gt; in NetworkWatcherRG after creating the
network. If automatic creation is disabled, supply an existing regional watcher. The
watcher itself stays in place when the stack is destroyed. Verify the flow logs are gone
from its resource group afterwards. Storage and monitoring charges apply.
