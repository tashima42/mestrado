package cmd

import (
	"github.com/spf13/cobra"
	"github.com/tashima42/disciplinas/CARS001/mom/promocoes/gateway"
)

var gatewayHTTPPort int

// gatewayCmd represents the gateway command
var gatewayCmd = &cobra.Command{
	Use:   "gateway",
	Short: "responsavel pela interacao com usuarios para cadastrar promocoes, listar e votar em promocoes",
	RunE: func(cmd *cobra.Command, args []string) error {
		g, err := gateway.NewGateway(rabbitMqURL, gatewayHTTPPort)
		if err != nil {
			return err
		}
		return g.Run()
	},
}

func init() {
	gatewayCmd.Flags().IntVarP(&gatewayHTTPPort, "http-port", "p", 8790, "http rest api port")

	rootCmd.AddCommand(gatewayCmd)
}
