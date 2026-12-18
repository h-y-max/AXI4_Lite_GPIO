module gpio_core
     #(parameter data_width=32
     )(input CLK,
       input reset_n,
//写接口
       input wr_en,
       input [31:0] wr_addr,
       input [data_width-1:0] wr_data,
       input [data_width/8-1:0] wr_strb,
       output reg [1:0] wr_resp,
//读接口
       input rd_en,
       input [31:0] rd_addr,
       output reg [data_width-1:0] rd_data,
       output reg [1:0] rd_resp,
//GPIO 引脚
       input [7:0] gpio_in,
       output [7:0] gpio_out,
       output [7:0] gpio_oe,//输出使能 
       
       output IRQ
    );
//内部寄存器定义
       reg [data_width-1:0] reg_dir;//方向控制
       reg [data_width-1:0] reg_out;//输出数据值
       reg [data_width-1:0] reg_in;//输入数据值
       reg [data_width-1:0] reg_ie;//中断使能
       reg [data_width-1:0] reg_irq_status;//中断状态
       reg [data_width-1:0] reg_irq_type;//中断类型
       reg [data_width-1:0] reg_irq_polarity;//极性
       reg [data_width-1:0] reg_irq_both_edges;//双边沿       
//写地址译码与合法性检查
       wire wr_addr_aligned;
       wire [2:0] wr_reg_sel;
       wire wr_addr_valid;
       wire wr_reg_readonly;
       
  assign wr_addr_aligned=(wr_addr[1:0]==2'b00);
  assign wr_reg_sel=wr_addr[4:2];
  assign wr_addr_valid=wr_addr_aligned && (wr_addr[31:5]==27'h0);
  assign wr_reg_readonly=(wr_reg_sel==3'b010);
  
  always@(*)begin
       if(!wr_addr_aligned)
          wr_resp=2'b10;//SLVERR:非对齐访问
       else if(!wr_addr_valid)
          wr_resp=2'b10;//SLVERR:越界访问
       else if(wr_reg_readonly)
          wr_resp=2'b10;//SLVERR:写只读寄存器
       else
          wr_resp=2'b00;//OKAY:合法写入
   end
//寄存器写入
   always@(posedge CLK)
     if(!reset_n)begin
        reg_dir<=32'h0;
        reg_out<=32'h0;
        reg_ie<=32'h0;  
        reg_irq_status<=32'h0;
        reg_irq_type<=32'h0;
        reg_irq_polarity<=32'h0;
        reg_irq_both_edges<=32'h0;
     end
     else if(wr_en && (wr_resp==2'b00))begin
        case(wr_reg_sel)
          3'b000:
            begin
              if(wr_strb[0])    reg_dir[7:0]<=wr_data[7:0];
              if(wr_strb[1])    reg_dir[15:8]<=wr_data[15:8];
              if(wr_strb[2])    reg_dir[23:16]<=wr_data[23:16];
              if(wr_strb[3])    reg_dir[31:24]<=wr_data[31:24];
            end
          3'b001:
            begin
              if(wr_strb[0])    reg_out[7:0]<=wr_data[7:0];
              if(wr_strb[1])    reg_out[15:8]<=wr_data[15:8];
              if(wr_strb[2])    reg_out[23:16]<=wr_data[23:16];
              if(wr_strb[3])    reg_out[31:24]<=wr_data[31:24];
            end
          3'b011:
            begin
              if(wr_strb[0])    reg_ie[7:0]<=wr_data[7:0];
              if(wr_strb[1])    reg_ie[15:8]<=wr_data[15:8];
              if(wr_strb[2])    reg_ie[23:16]<=wr_data[23:16];
              if(wr_strb[3])    reg_ie[31:24]<=wr_data[31:24];
            end
          3'b101:
              if(wr_strb[0])    
                  reg_irq_type[7:0]<=wr_data[7:0]; 
          3'b110:
              if(wr_strb[0])    
                  reg_irq_polarity[7:0]<=wr_data[7:0]; 
          3'b111:
              if(wr_strb[0])    
                  reg_irq_both_edges[7:0]<=wr_data[7:0];  
        endcase
      end
//GPIO输入采样
       reg [7:0] gpio_in_ff0;
       reg [7:0] gpio_in_ff1;
       reg [7:0] gpio_in_ff2;
       wire [7:0] pedge;
       wire [7:0] nedge;
       
     always@(posedge CLK)begin
        gpio_in_ff0<=gpio_in;
        gpio_in_ff1<=gpio_in_ff0;
        gpio_in_ff2<=gpio_in_ff1;
     end
     
     assign pedge=gpio_in_ff1 & ~gpio_in_ff2;
     assign nedge=~gpio_in_ff1 & gpio_in_ff2;
     
     always@(posedge CLK)
        if(!reset_n)
           reg_in<=32'h0;
        else
           reg_in<={24'h0,gpio_in_ff1};
//中断触发条件生成
      reg [7:0] irq_trig;
      integer i;
      
      always@(*)begin
          for(i=0;i<8;i=i+1)begin
             if(reg_irq_type[i])begin//边沿模式
                if(reg_irq_both_edges[i])
                   irq_trig[i]=pedge[i]|nedge[i];
                else if(reg_irq_polarity[i])
                   irq_trig[i]=nedge[i];
                else
                   irq_trig[i]=pedge[i];
             end
             else begin//电平模式
                if(reg_irq_polarity[i])
                   irq_trig[i]=~gpio_in_ff1[i];
                else
                   irq_trig[i]=gpio_in_ff1[i];
             end
          end
      end
//W1C 中断状态寄存器
     wire [7:0] irq_clr_mask;
     
     assign irq_clr_mask=(wr_en && (wr_resp==2'b00) && (wr_reg_sel==3'b100) && wr_strb[0])? wr_data[7:0]:8'h00;

     always@(posedge CLK)
         if(!reset_n)
             reg_irq_status<=32'h0;
         else
             reg_irq_status[7:0]<=(reg_irq_status[7:0] & ~irq_clr_mask)|irq_trig;        
//读地址译码
         wire rd_addr_aligned;
         wire [2:0] rd_reg_sel;
         wire rd_addr_valid;
         
     assign rd_addr_aligned=(rd_addr[1:0]==2'b00);
     assign rd_reg_sel=rd_addr[4:2];
     assign rd_addr_valid=rd_addr_aligned && (rd_addr[31:5]==27'h0);
     
     always@(*)begin
        if(!rd_addr_aligned)   
           rd_resp=2'b10;
        else if(!rd_addr_valid)
           rd_resp=2'b10;
        else
           rd_resp=2'b00;
     end
     
     always@(*)begin
        rd_data=32'h0;
        case(rd_reg_sel)
          3'b000:rd_data=reg_dir;
          3'b001:rd_data=reg_out;
          3'b010:rd_data=reg_in;
          3'b011:rd_data=reg_ie;
          3'b100: rd_data = reg_irq_status;
          3'b101: rd_data = reg_irq_type;
          3'b110: rd_data = reg_irq_polarity;
          3'b111: rd_data = reg_irq_both_edges;
         default:rd_data=32'h0;
        endcase
      end
    
    assign IRQ =|(reg_irq_status[7:0] & reg_ie[7:0]);
//GPIO输出到引脚
     assign gpio_out=reg_out[7:0];
     assign gpio_oe=reg_dir[7:0];
     
endmodule
