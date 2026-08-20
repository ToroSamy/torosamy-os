cmake_minimum_required(VERSION 3.20)

project(torosamy-os LANGUAGES C ASM)

# 告诉 CMake 在编译器健全性检查（Compiler Check）时，只尝试编译生成静态库
# 原因：内核开发处于裸机环境，没有 libc 库，默认生成可执行文件的检查会因找不到入口符号（main/exit）而失败报错
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)


# ==============================================================================
# 2. 内核路径与编译选项配置
# ==============================================================================

# 定义内核源码所在的绝对路径
set(KERNEL_DIR ${CMAKE_CURRENT_SOURCE_DIR}/source/kernel)

# 定义裸机/内核专用的 GCC 编译选项列表
set(KERNEL_CFLAGS
    -ffreestanding         # 独立裸机环境，不依赖标准 C 运行库，主函数不强求标准签名
    -fno-stack-protector   # 禁用栈保护（Canary 检查），内核尚未初始化安全金丝雀机制
    -fno-pie               # 禁用位置无关可执行文件（PIE）
    -fno-pic               # 禁用位置无关代码（PIC），内核使用固定或高半核地址链接
    -mno-red-zone          # 禁用 x86_64 ABI 的 128 字节红区（Red Zone），防止硬件中断踩坏栈数据
    -mcmodel=kernel        # 使用内核代码模型，限制符号地址落在高半核 64 位寻址范围（通常 >= -2GB）
    -g                     # 生成调试信息，供 GDB 映射源码、函数和行号
    -O0                    # 调试阶段关闭优化，便于单步观察变量和控制流
    -W                     # 启用基本警告
    -Wextra                # 启用额外警告，提升裸机代码安全性
)


# ==============================================================================
# 3. 定义内核可执行目标与构建属性
# ==============================================================================

# 创建可执行目标 kernel.elf，由启动汇编（boot.S）和内核入口 C 文件（main.c）共同编译而成
add_executable(kernel.elf
    ${KERNEL_DIR}/src/boot.S
    ${KERNEL_DIR}/src/main.c
)

# 为 kernel.elf 应用上面定义的独立内核编译参数（PRIVATE 表示参数仅作用于自身）
target_compile_options(kernel.elf PRIVATE ${KERNEL_CFLAGS})

# 指定头文件包含搜索路径（即 #include "xxx.h" 会去 source/kernel/include 寻找）
target_include_directories(kernel.elf PRIVATE ${KERNEL_DIR}/include)

# 配置内核专用的链接器参数
target_link_options(kernel.elf PRIVATE
    -nostdlib                                         # 不链接任何系统标准 C 库与启动文件
    -static                                           # 静态链接所有符号
    -no-pie                                           # 禁用 PIE 链接
    -Wl,--build-id=none                               # 传递给 ld 链接器：不生成 .note.gnu.build-id 段（精简裸机二进制）
    -T ${CMAKE_CURRENT_SOURCE_DIR}/config/kernel.ld    # 指定内核自定义链接脚本，精确控制内存布局与高半核映射
)

# 设置目标属性，确保输出文件名固定为 kernel.elf
set_target_properties(kernel.elf PROPERTIES OUTPUT_NAME kernel.elf)


# ==============================================================================
# 4. 生成可启动的 ISO 镜像（GRUB 引导）
# ==============================================================================

# 定义打包 ISO 时的临时目录结构路径（位于 build/iso）
set(ISO_ROOT ${CMAKE_BINARY_DIR}/iso)

# 定义最终输出的 ISO 镜像文件路径（位于 build/torosamy-os.iso）
set(ISO_FILE ${CMAKE_BINARY_DIR}/${PROJECT_NAME}.iso)

# 自定义构建命令：定义从 kernel.elf 到生成 torosamy-os.iso 的完整制作流水线
add_custom_command(
    OUTPUT ${ISO_FILE}
    # 步骤 1: 清理旧的 ISO 临时打包目录
    COMMAND ${CMAKE_COMMAND} -E rm -rf ${ISO_ROOT}
    # 步骤 2: 创建标准的 GRUB 引导目录结构
    COMMAND ${CMAKE_COMMAND} -E make_directory ${ISO_ROOT}/boot/grub
    # 步骤 3: 将编译好的内核二进制文件复制到 ISO 的 /boot/ 目录下
    COMMAND ${CMAKE_COMMAND} -E copy $<TARGET_FILE:kernel.elf> ${ISO_ROOT}/boot/kernel.elf
    # 步骤 4: 将工程中的 grub.cfg 复制到 ISO 的 /boot/grub/ 目录下
    COMMAND ${CMAKE_COMMAND} -E copy ${CMAKE_CURRENT_SOURCE_DIR}/config/grub.cfg ${ISO_ROOT}/boot/grub/grub.cfg
    # 步骤 5: 调用 grub-mkrescue 命令，将打包目录制作成支持多架构启动的 Hybrid ISO
    COMMAND grub-mkrescue -o ${ISO_FILE} ${ISO_ROOT}
    # 依赖项：当 kernel.elf 或 grub.cfg 发生改变时，自动重新触发该命令
    DEPENDS kernel.elf ${CMAKE_CURRENT_SOURCE_DIR}/config/grub.cfg
    VERBATIM                                          # 保证命令行参数按字面含义原样传递，避免转义问题
)

# 定义伪目标 iso，使得执行 `cmake --build build --target iso`（或 `make iso`）时触发打包
add_custom_target(iso DEPENDS ${ISO_FILE})

add_custom_target(run-qemu
    COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/scripts/start.sh
    DEPENDS iso
    USES_TERMINAL
    VERBATIM
)

add_custom_target(debug-qemu
    COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/scripts/debug.sh
    DEPENDS iso
    USES_TERMINAL
    VERBATIM
)


# ==============================================================================
# 5. 辅助调试目标（检查内核 ELF 段信息）
# ==============================================================================

# 定义伪目标 check-kernel，执行 `make check-kernel` 可一键查看内核 ELF 各段的虚拟内存地址（VMA）和加载地址（LMA）
add_custom_target(check-kernel
    COMMAND ${CMAKE_OBJDUMP} -h $<TARGET_FILE:kernel.elf>
    DEPENDS kernel.elf
    VERBATIM
)