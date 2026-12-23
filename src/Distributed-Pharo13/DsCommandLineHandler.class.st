"
I let Pharo 13 find a command of this library by its name alone, as later versions do:

	pharo --headless my.image distributed-worker --help

Without me, Pharo 13 finds it only after the word clap, which later versions refuse. A subclass of mine says the name of one command, and I give the command to Clap. The baseline loads my package in Pharo 13 only.
"
Class {
	#name : 'DsCommandLineHandler',
	#superclass : 'ClapCommandLineHandler',
	#category : 'Distributed-Pharo13',
	#package : 'Distributed-Pharo13'
}

{ #category : 'testing' }
DsCommandLineHandler class >> isAbstract [

	^ self == DsCommandLineHandler
]

{ #category : 'accessing' }
DsCommandLineHandler >> arguments [
	"Clap finds the command by its name, which the superclass has removed."

	^ { self class commandName } , super arguments
]
