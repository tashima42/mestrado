// Package cmd executes the cmd
package cmd

import (
	"os"

	"github.com/spf13/cobra"
)

var rabbitMqURL string

// promocaoPrivateKeyPath string
// promocaoPublicKeyPath  string

// rootCmd represents the base command when called without any subcommands
var rootCmd = &cobra.Command{
	Use:   "promocoes",
	Short: "Find, rank and send promocoes",
	// Run: func(cmd *cobra.Command, args []string) { },
}

// Execute adds all child commands to the root command and sets flags appropriately.
// This is called by main.main(). It only needs to happen once to the rootCmd.
func Execute() {
	err := rootCmd.Execute()
	if err != nil {
		os.Exit(1)
	}
}

func init() {
	// Here you will define your flags and configuration settings.
	// Cobra supports persistent flags, which, if defined here,
	// will be global for your application.

	rootCmd.PersistentFlags().StringVar(&rabbitMqURL, "rabbitmq-url", "amqp://user:password@localhost:5672/", "RabbitMQ connection URL")

	// rootCmd.PersistentFlags().StringVar(&promocaoPublicKeyPath, "promocao-public-key-path", "./promocao/promocao.pub", "Promocao public key path")
	// rootCmd.PersistentFlags().StringVar(&promocaoPrivateKeyPath, "promocao-private-key-path", "./promocao/promocao.key", "Promocao private key path")
}
