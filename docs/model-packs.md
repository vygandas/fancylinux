# Optional Qwen3 chat models

The installer includes Qwen3 0.6B. The secondary PC may have 8 GiB of VRAM
and 32 GiB of RAM. Start with 4B and try 8B once you have checked available
memory and response times under your usual workload. Harness checks the
memory currently available and tests the selected model locally.

| Official model card | Q4_K_M single file | Download |
| --- | --- | --- |
| [Qwen3 4B](https://huggingface.co/Qwen/Qwen3-4B-GGUF) | [Pinned file and SHA-256](https://huggingface.co/Qwen/Qwen3-4B-GGUF/blob/bc640142c66e1fdd12af0bd68f40445458f3869b/Qwen3-4B-Q4_K_M.gguf) | 2.5 GB |
| [Qwen3 8B](https://huggingface.co/Qwen/Qwen3-8B-GGUF) | [Pinned file and SHA-256](https://huggingface.co/Qwen/Qwen3-8B-GGUF/blob/7c41481f57cb95916b40956ab2f0b139b296d974/Qwen3-8B-Q4_K_M.gguf) | 5.03 GB |

## Prepare on a connected computer

From a FancyLinux checkout in Linux or WSL, run one command as a regular
user. Replace `4b` with `8b` in both commands to try the larger model.

```bash
bash scripts/prepare-chat-model.sh 4b "$HOME/FancyLinux-models"
```

The script needs Bash, curl and GNU coreutils. It requests one public file
from the pinned Qwen repository revision and verifies its SHA-256 before
renaming the temporary download. Existing files are verified in place. If
verification fails, move the suspect file aside and try again. No login,
installer changes or background downloads are involved.

## Move to the offline computer

1. Copy the verified `.gguf` file to `~/Documents/Harness/Models/` in the
   target user's home directory. Create the folder if needed. Use a transfer
   drive that supports files larger than 4 GB for the 8B model.
2. If the target has a checkout, recheck the copy without network access.

   ```bash
   bash scripts/prepare-chat-model.sh --check 4b "$HOME/Documents/Harness/Models"
   ```

3. Open **Harness → Models → Rescan**. Choose **Test & use** beside the
   model. After a successful offline test, keep it selected or switch to
   **Automatic** to adapt to changes in free memory.

GPU and Hybrid labels estimate how much work can run on the NVIDIA GPU.
Hybrid shares the workload with the CPU. Automatic favors the largest tested
model that can keep at least 80% of its weights in available VRAM after
reserves. It can fall back to the bundled model when the GPU is busy. CPU
systems use available RAM. All selections must leave room for CPU fallback.
