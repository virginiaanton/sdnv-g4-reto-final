/*
 * sdedge.p4 - Plano de datos de la KNF wan (reto final SDNV, grupo G4)
 *
 * Sustituye al OVS + Ryu de la wan de la P3.2. Las decisiones son las mismas,
 * pero ahora las toma este programa con las entradas que carga el controlador.
 *
 * Puertos de BMv2 (los mismos números que los puertos OpenFlow de la P3.2, D-005):
 *   1 = axswan  (túnel VXLAN hacia access, es decir, hacia la sede)
 *   2 = net1    (red MPLS)
 *   3 = cpewan  (túnel VXLAN hacia la cpe, es decir, hacia Internet)
 */
#include <core.p4>
#include <v1model.p4>

const bit<16> TYPE_IPV4 = 0x0800;

/* ---------- Cabeceras ---------- */

header ethernet_t {
    bit<48> dstAddr;
    bit<48> srcAddr;
    bit<16> etherType;
}

header ipv4_t {
    bit<4>  version;
    bit<4>  ihl;
    bit<8>  diffserv;
    bit<16> totalLen;
    bit<16> identification;
    bit<3>  flags;
    bit<13> fragOffset;
    bit<8>  ttl;
    bit<8>  protocol;
    bit<16> hdrChecksum;
    bit<32> srcAddr;
    bit<32> dstAddr;
}

struct headers {
    ethernet_t ethernet;
    ipv4_t     ipv4;
}

struct metadata { }

/* ---------- Parser: qué cabeceras se leen ---------- */

parser MyParser(packet_in packet,
                out headers hdr,
                inout metadata meta,
                inout standard_metadata_t standard_metadata) {
    state start {
        transition parse_ethernet;
    }
    state parse_ethernet {
        packet.extract(hdr.ethernet);
        transition select(hdr.ethernet.etherType) {
            TYPE_IPV4: parse_ipv4;
            default:   accept;      /* ARP y lo demás: solo Ethernet */
        }
    }
    state parse_ipv4 {
        packet.extract(hdr.ipv4);
        transition accept;
    }
}

control MyVerifyChecksum(inout headers hdr, inout metadata meta) {
    apply { }   /* no se modifica ninguna cabecera, no hay nada que comprobar */
}

/* ---------- Ingress: la decisión de reenvío ---------- */

control MyIngress(inout headers hdr,
                  inout metadata meta,
                  inout standard_metadata_t standard_metadata) {

    /* Un contador por entrada de la tabla, como n_packets en OpenFlow */
    direct_counter(CounterType.packets_and_bytes) sdwan_counter;

    action drop() {
        mark_to_drop(standard_metadata);
    }
    action forward(bit<9> port) {
        standard_metadata.egress_spec = port;
    }
    action broadcast(bit<16> grp) {
        standard_metadata.mcast_grp = grp;   /* el grupo dice por qué puertos se copia */
    }

    /*
     * Las tres claves son ternarias (valor + máscara): cada regla dice qué
     * campos le importan y pone máscara 0 en los demás. Si varias entradas
     * coinciden, gana la de más prioridad, como en OpenFlow.
     */
    table sdwan_fwd {
        key = {
            standard_metadata.ingress_port: ternary;
            hdr.ethernet.dstAddr:           ternary;
            hdr.ipv4.dstAddr:               ternary;
        }
        actions = {
            forward;
            broadcast;
            drop;
        }
        default_action = drop();   /* lo que no case con nada se descarta */
        counters = sdwan_counter;
        size = 64;
    }

    apply {
        sdwan_fwd.apply();
    }
}

/* ---------- Egress: no devolver un paquete por donde entró ---------- */

control MyEgress(inout headers hdr,
                 inout metadata meta,
                 inout standard_metadata_t standard_metadata) {
    apply {
        if (standard_metadata.egress_port == standard_metadata.ingress_port) {
            mark_to_drop(standard_metadata);
        }
    }
}

control MyComputeChecksum(inout headers hdr, inout metadata meta) {
    apply { }   /* no se cambia ningún campo, el checksum sigue valiendo */
}

/* ---------- Deparser: se vuelven a escribir las cabeceras ---------- */

control MyDeparser(packet_out packet, in headers hdr) {
    apply {
        packet.emit(hdr.ethernet);
        packet.emit(hdr.ipv4);   /* emit solo escribe las cabeceras válidas */
    }
}

V1Switch(
    MyParser(),
    MyVerifyChecksum(),
    MyIngress(),
    MyEgress(),
    MyComputeChecksum(),
    MyDeparser()
) main;
