/usr/lib/dsp - DSP-side libraries (skels) for FastRPC on iceland
=================================================================

libcdsprpc searches, in this order:
  1. DSP_LIBRARY_PATH if set, otherwise ADSP_LIBRARY_PATH (semicolon-separated);
  2. the board directory from /usr/share/qcom/conf.d/iceland.yaml
     (/usr/share/qcom/kaanapali/OnePlus/iceland/dsp: fastrpc_shell_3,
     fastrpc_shell_unsigned_3 from iceland-firmware);
  3. /usr/lib/rfsa/adsp and /usr/lib/dsp.

Packages that ship their own skels (llama.cpp ggml-hexagon, test programs)
install them into /usr/lib/dsp. Python wheels (onnxruntime-qnn) keep their
skels in the wheel directory and set ADSP_LIBRARY_PATH themselves; do not set
DSP_LIBRARY_PATH globally, it hides ADSP_LIBRARY_PATH.

Qualcomm SDK / QNN / QAIRT binaries are never shipped by this project's
packages: they come from the user's own pip / SDK download.

CPU latency QoS: clients that ask for RPC_PM_QOS get a /dev/cpu_dma_latency
vote while they run (patch 0003) if they may open that node. It is root-only by
default; the optional rule /usr/share/doc/fastrpc-iceland/62-cpu-dma-latency.rules
(copy to /etc/udev/rules.d/) grants it to the seat user. FASTRPC_PM_QOS=0 turns
the vote off for one process.

NPU access for the seat user: /usr/lib/udev/rules.d/61-fastrpc-cdsp.rules.
