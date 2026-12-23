"
I start DsWorkerCommand in Pharo 13:

	pharo --headless my.image distributed-worker --host the.pool.machine --port 7077 --secret-file secret.txt
"
Class {
	#name : 'DsWorkerCommandLineHandler',
	#superclass : 'DsCommandLineHandler',
	#category : 'Distributed-Pharo13',
	#package : 'Distributed-Pharo13'
}

{ #category : 'accessing' }
DsWorkerCommandLineHandler class >> commandName [

	^ DsWorker commandName
]

{ #category : 'accessing' }
DsWorkerCommandLineHandler class >> description [

	^ 'Work for a DsPool, until it ends'
]
