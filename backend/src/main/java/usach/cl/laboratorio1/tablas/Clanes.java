package usach.cl.laboratorio1.tablas;

import lombok.Data;

@Data
public class Clanes {
    private Integer idClan;
    private Integer idLider;
    private String nombreClan;
    private String faccion; // facción del clan (derivada de sus miembros)
}