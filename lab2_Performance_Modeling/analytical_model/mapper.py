from heapq import nsmallest
from itertools import product

from analytical_model.eyeriss import (
    EyerissAnalyzer,
    AnalysisResult,
    EyerissHardwareParam,
    EyerissMappingParam,
    PSUM_DATA_SIZE,
)
from layer_info import Conv2DShapeParam, MaxPool2DShapeParam


class EyerissMapper:
    cnt = 0

    def __init__(
        self,
        name: str | None,
    ) -> None:
        self.name = name if name is not None else f"mapping_{EyerissMapper.cnt}"
        self.analyzer = EyerissAnalyzer(name=self.name)
        EyerissMapper.cnt += 1

    def run(
        self,
        conv2d: Conv2DShapeParam,
        maxpool: MaxPool2DShapeParam | None = None,
        num_solutions: int = 1,
    ) -> list[AnalysisResult]:
        print(conv2d)
        self.analyzer.conv_shape = conv2d
        self.analyzer.maxpool_shape = maxpool
        results = []

        for hardware in self.generate_hardware():
            self.hardware = hardware

            for mapping in self.generate_mappings():
                self.analyzer.mapping = mapping
                res = self.analyzer.summary
                results.append(res)

        results = nsmallest(num_solutions, results, key=self.evaluate)
        return results

    def evaluate(self, metrics: AnalysisResult) -> float:
        score = 0
        
        macs = metrics["macs"]
        latency = metrics["latency"]
        dram_access = metrics["dram_access"]
        glb_access = metrics["glb_access"]
        peak_performance = metrics["peak_performance"]
        peak_bandwidth = metrics["peak_bandwidth"]
        operational_intensity = metrics["intensity"]
        
        # 1. 計算與 roofline 折點的距離
        oi_critical = peak_performance / peak_bandwidth
        distance = abs(operational_intensity - oi_critical)
        oi_score = -distance
        
        # 2. 評估效能
        performance = macs / latency
        
        # 3. 記憶體存取效率
        dram_efficiency = -dram_access
        
        # 4. GLB 存取效率
        glb_efficiency = -glb_access
        
        # 5. 重用率
        utilization = macs / (peak_bandwidth * latency)
        
        w1 = 0.3  
        w2 = 0.2  
        w3 = 0.2  
        w4 = 0.1  
        w5 = 0.2  

        score = (
            w1 * performance +
            w2 * dram_efficiency +
            w3 * glb_efficiency +
            w4 * utilization +
            w5 * oi_score
        )
        
        return score


    @property
    def hardware(self) -> EyerissHardwareParam:
        return self.analyzer.hardware

    @hardware.setter
    def hardware(self, hardware_param: EyerissHardwareParam) -> None:
        assert isinstance(hardware_param, EyerissHardwareParam)
        self.analyzer.hardware = hardware_param

    def p_avaliable(self) -> list[int]:
        p_max = self.hardware.psum_spad_size // PSUM_DATA_SIZE
        return list(range(1, p_max + 1))

    def q_avaliable(self) -> list[int]:
        q_max = self.hardware.ifmap_spad_size // self.analyzer.conv_shape.S
        return list(range(1, q_max + 1))

    def e_available(self) -> list[int]:
        hw_strips = self.hardware.pe_array_h // self.analyzer.conv_shape.R
        e_max = self.hardware.pe_array_w * hw_strips
        return list(range(1, min(e_max, self.analyzer.conv_shape.E) + 1))

    def r_available(self) -> list[int]:
        r_max = self.hardware.pe_array_h // self.analyzer.conv_shape.R
        return list(range(1, r_max + 1))

    def t_available(self) -> list[int]:
        num_pes = self.hardware.pe_array_h * self.hardware.pe_array_w
        t_max = num_pes // self.analyzer.conv_shape.R
        return list(range(1, t_max + 1))

    def m_available(self) -> list[int]:
        m_max = self.analyzer.conv_shape.M
        return list(
            m for m in range(1, m_max + 1) if self.analyzer.conv_shape.M % m == 0
        )

    def validate(self, mapping) -> bool:
        m, n, e, p, q, r, t = mapping

        # pq constraints
        if p * q > self.hardware.filter_spad_size // self.analyzer.conv_shape.S:
            return False

        # e constraints
        if (
            e % self.hardware.pe_array_w != 0
            and e != self.hardware.pe_array_w // 2
            and self.analyzer.conv_shape.E != e
        ):
            return False

        # rt constraints
        if (
            r * t
            != self.hardware.pe_array_h
            * self.hardware.pe_array_w
            // self.analyzer.conv_shape.R
            // e
        ):
            return False

        # m constraints
        if m % p != 0:
            return False

        return True

    def generate_mappings(self, verbose: bool = False) -> list[EyerissMappingParam]:
        candidate_solutions = []
        #! <<<========= Implement here =========>>>

        # 使用 product 建立所有可能的 mapping 組合
        all_mappings = product(
            self.m_available(),
            [self.analyzer.conv_shape.N],
            self.e_available(),
            self.p_avaliable(),
            self.q_avaliable(),
            self.r_available(),
            self.t_available(),
        )

        for mapping in all_mappings:
            if self.validate(mapping):
                # 建立合法的 mapping 參數
                m, n, e, p, q, r, t = mapping
                candidate_solutions.append(EyerissMappingParam(m, n, e, p, q, r, t))
    
        if verbose:
            print(f"Generated {len(candidate_solutions)} valid mappings")

        return candidate_solutions

    def generate_hardware(self) -> list[EyerissHardwareParam]:
        candidate_solutions = []
        pe_array_h_list = [3, 6]  # add more values to explore more solutions
        pe_array_w_list = [4, 6, 8]  # add more values to explore more solutions
        ifmap_spad_size_list = [12]
        filter_spad_size_list = [48]
        psum_spad_size_list = [16]
        glb_size_list = [64 * 2**10]
        bus_bw_list = [4]
        noc_bw_list = [4]

        #! <<<========= Implement here =========>>>
        candidate_solutions = product(
            pe_array_h_list,
            pe_array_w_list,
            ifmap_spad_size_list,
            filter_spad_size_list,
            psum_spad_size_list,
            glb_size_list,
            bus_bw_list,
            noc_bw_list,
        )
        candidate_solutions = [EyerissHardwareParam(*m) for m in candidate_solutions]
        return candidate_solutions
