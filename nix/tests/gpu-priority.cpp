#include "gpuprobe.hpp"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <cassert>

using namespace caelestia::services::gpu;

int main() {
    QTemporaryDir root;
    assert(root.isValid());
    const auto write = [](const QString& path, const QByteArray& value) {
        assert(QDir().mkpath(QFileInfo(path).absolutePath()));
        QFile file(path);
        assert(file.open(QIODevice::WriteOnly));
        assert(file.write(value) == value.size());
    };

    const auto intel = root.filePath("intel");
    const auto amd = root.filePath("amd");
    write(intel + "/max_link_width", "255\n");
    write(amd + "/max_link_width", "16\n");
    write(amd + "/gpu_busy_percent", "0\n");
    const auto idle = genericPriority(amd, false);
    assert(idle > genericPriority(intel, false));

    // A boot iGPU with a counter or Xe PMU must not outrank an idle dGPU.
    write(intel + "/boot_vga", "1\n");
    assert(idle > genericPriority(intel, true));
    write(intel + "/drm/card0/engines/rcs0/busy_percent", "99\n");
    const auto integrated = genericPriority(intel, false);
    assert(integrated > genericPriority(QString(), false));
    assert(idle > integrated);

    // Prefer a usable counter over a PCI device without a supported source.
    assert(QFile::remove(amd + "/gpu_busy_percent"));
    assert(integrated > genericPriority(amd, false));

    // Device-local PCIe controls still identify a sleeping Radeon.
    write(amd + "/power/runtime_status", "suspended\n");
    write(amd + "/pp_dpm_pcie", "");
    write(amd + "/gpu_busy_percent", "0\n");
    assert(genericPriority(amd, false) == idle);

    // AMD integrated graphics can reserve memory too.
    write(intel + "/mem_info_vram_total", "1073741824\n");
    assert(genericPriority(intel, false) == integrated);
}
